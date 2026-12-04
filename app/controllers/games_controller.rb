class GamesController < ApplicationController
  MAX_WORDS = 50
  MAX_WORD_LENGTH = 20
  KANA_WORD = /\A[ぁ-ゖァ-ヺー]+\z/ # ひらがな・カタカナ・長音記号
  # Azure の安全チェックで止められたときのエラーの種類（moderation_blocked は gpt-image、content_policy_violation は依頼文で止められたとき）
  MODERATION_ERROR_CODES = %w[moderation_blocked content_policy_violation].freeze

  before_action :check_words, only: [:create]

  def index
  end

  def create
    words = params[:words]
    # 保存先のユーザーを、Azure を呼ぶ前に決める（ゲストがいないときに料金だけかからないように）
    user = current_user || User.guest
    return render json: { error: '画像生成エラー:<br>ゲストのユーザーが見つかりません' }, status: :internal_server_error if user.nil?

    translated_words = TranslationService.translate(@filtered_words.join(','))
    filename = translated_words.clone
    puts filename
    image_bytes, http_status, error_code, generate_model = generate_image(translated_words)

    # DBへ保存
    image_generate = ImageGenerate.new(
      user:,
      word_chain: words.join(','),
      prompt: filename,
      http_status:,
      generate_model:
    )

    if http_status == 200
      image_generate.image.attach(io: StringIO.new(image_bytes), filename: "#{filename}.jpg", content_type: 'image/jpeg')
      image_data = Base64.encode64(image_bytes)
      response_body = { image: image_data, filename: }
    else
      response_body = { error: generate_error_message(error_code) }
    end
    image_generate.save!
    image_url = "https://word-chain-image-generator.onrender.com/images/#{image_generate.id}"
    shortened_url = TinyUrlService.shorten(image_url)
    response_body[:image_url] = shortened_url
    render json: response_body, status: (http_status == 200 ? :ok : :internal_server_error)
  end

  def term_of_service
  end

  def privacy_policy
  end

  def maintenance
  end

  private

  # 画像生成の前に単語を確かめる。だめなときは、ここでエラーを返して create に進まない
  def check_words
    words = params[:words]
    return render_word_error('単語が正しくありません', :bad_request) unless valid_words?(words)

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

  def generate_image(translated_words)
    generate_model = 'gpt-image-1.5'
    image_bytes, http_status, error_code = GptImageService.query(translated_words)
    [image_bytes, http_status, error_code, generate_model]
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
