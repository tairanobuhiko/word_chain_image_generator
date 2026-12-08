class GamesController < ApplicationController
  MIN_WORDS = 5 # 画像を作れるのは、ことばを 5 つ以上つないだとき（#123。画面の画像生成ボタンと同じ決まり）
  MAX_WORDS = 50
  MAX_WORD_LENGTH = 20
  KANA_WORD = /\A[ぁ-ゖァ-ヺー]+\z/ # ひらがな・カタカナ・長音記号
  # Azure の安全チェックで止められたときのエラーの種類（moderation_blocked は gpt-image、content_policy_violation は依頼文で止められたとき）
  MODERATION_ERROR_CODES = %w[moderation_blocked content_policy_violation].freeze
  GENERATE_MODEL = 'gpt-image-1.5'.freeze
  GENERATION_LIMIT_MESSAGES = {
    guest: "今日つくれるのは #{GenerationLimit::GUEST_DAILY_LIMIT} 回までだよ。<br>また明日あそんでね",
    user: "今日つくれるのは #{GenerationLimit::USER_DAILY_LIMIT} 回までだよ。<br>また明日あそんでね",
    site: '今日はみんなでたくさん作ったので、おしまい。<br>また明日あそんでね'
  }.freeze

  # 外部サービス（不適切語チェック・翻訳・Azure）を呼ぶ前に、保存先のユーザーと回数の上限を確かめる
  before_action :set_generation_user, only: [:create]
  before_action :check_generation_limit, only: [:create]
  before_action :check_words, only: [:create]

  def index
    # 今日あと何回作れるか（#74）。ゲストのユーザーがいないときは出さない
    user = current_user || User.guest
    @remaining = GenerationLimit.remaining(user:, ip_hash: GenerationLimit.hash_ip(client_ip)) if user
  end

  # 隠しモード /kana（#95）。ゲーム画面と同じで、入力欄だけを書き込める欄にして、かな入力（IME）で打てるようにする
  def kana
    index
    @kana_mode = true
    render :index
  end

  def create
    words = params[:words]
    translated_words = TranslationService.translate(@filtered_words.join(','))
    filename = translated_words.clone
    puts filename
    style = ImageStyle.resolve(params[:style]) # 画風（#111）。訳した単語の後ろに足して送る

    # DBへ保存（生成中として先に保存し、回数に数える）
    image_generate = reserve_generation(words, filename, style.key)
    return render_limit_error if image_generate.nil?

    image_bytes, http_status, error_code = GptImageService.query("#{translated_words}. #{style.prompt}")
    image_generate.http_status = http_status

    if http_status == 200
      image_generate.image.attach(io: StringIO.new(image_bytes), filename: "#{filename}.jpg", content_type: 'image/jpeg')
      image_data = Base64.encode64(image_bytes)
      response_body = { image: image_data, filename:, image_style: style.label }
    else
      response_body = { error: generate_error_message(error_code) }
    end
    image_generate.save!
    image_url = "https://word-chain-image-generator.onrender.com/images/#{image_generate.id}"
    shortened_url = TinyUrlService.shorten(image_url)
    response_body[:image_url] = shortened_url
    response_body[:remaining] = remaining_now
    render json: response_body, status: (http_status == 200 ? :ok : :internal_server_error)
  end

  def term_of_service
  end

  def privacy_policy
  end

  def maintenance
  end

  private

  # 保存先のユーザー（ゲストがいないときは、Azure を呼ばずにエラー）と、アクセス元の IP アドレスのハッシュを決める
  def set_generation_user
    @generation_user = current_user || User.guest
    @ip_hash = GenerationLimit.hash_ip(client_ip)
    render json: { error: '画像生成エラー:<br>ゲストのユーザーが見つかりません' }, status: :internal_server_error if @generation_user.nil?
  end

  # Render の前にある Cloudflare が、利用者の IP アドレスを CF-Connecting-IP に入れる（remote_ip は Cloudflare の IP になる）
  def client_ip
    request.headers['CF-Connecting-IP'].presence || request.remote_ip
  end

  def check_generation_limit
    @limit_reached = GenerationLimit.reached(user: @generation_user, ip_hash: @ip_hash)
    render_limit_error if @limit_reached
  end

  def render_limit_error
    render json: { error: GENERATION_LIMIT_MESSAGES.fetch(@limit_reached), remaining: remaining_now },
           status: :too_many_requests
  end

  # 今日あと何回作れるか（#74）。画面の表示を、生成のあとの回数に合わせるために返す
  def remaining_now
    GenerationLimit.remaining(user: @generation_user, ip_hash: @ip_hash).to_h
  end

  # 上限をもう一度確かめてから、生成中の記録を作る。上限に達していれば nil を返す
  # 同じユーザー（ゲストは全員で 1 行）の同時の依頼が上限を超えないように、ユーザーの行をロックする
  def reserve_generation(words, prompt, image_style)
    @generation_user.with_lock do
      @limit_reached = GenerationLimit.reached(user: @generation_user, ip_hash: @ip_hash)
      next if @limit_reached

      ImageGenerate.create!(user: @generation_user, word_chain: words.join(','), prompt:,
                            http_status: ImageGenerate::PROCESSING_STATUS, generate_model: GENERATE_MODEL,
                            ip_hash: @ip_hash, image_style:)
    end
  end

  # 画像生成の前に単語を確かめる。だめなときは、ここでエラーを返して create に進まない
  def check_words
    words = params[:words]
    return render_word_error('単語が正しくありません', :bad_request) unless valid_words?(words)
    return render_word_error("ことばを #{MIN_WORDS} こ つなぐと 画像を つくれるよ", :bad_request) if words.length < MIN_WORDS

    @filtered_words = WordFilterService.filter_words(words)
    if @filtered_words.nil?
      render_word_error('単語のチェックができませんでした。時間をおいてもう一度試してね', :service_unavailable)
    elsif words.length != @filtered_words.length
      render_word_error('不適切な単語が含まれています', :not_acceptable)
    end
  end

  def render_word_error(message, status)
    render json: { error: "画像生成エラー:<br>#{message}" }, status:
  end

  def valid_words?(words)
    words.is_a?(Array) &&
      words.length.between?(1, MAX_WORDS) &&
      words.all? { |word| word.is_a?(String) && word.length <= MAX_WORD_LENGTH && word.match?(KANA_WORD) }
  end

  # 画像生成に失敗したときに、子どもに見せる言葉。ステータスコードなどはログにだけ残す
  def generate_error_message(error_code)
    if MODERATION_ERROR_CODES.include?(error_code)
      'うまく絵にできなかったよ。<br>ちがうことばで試してね'
    else
      'うまく絵にできなかったよ。<br>時間をおいてもう一度試してね'
    end
  end
end
