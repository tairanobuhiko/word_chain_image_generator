# 画像生成の 1 日の回数の上限。「1 日」は日本時間の 0 時で切り替わる（config.time_zone = "Tokyo"）
# 数えるのは、画像ができたものと生成中のものだけ。失敗した生成は数えない（#59）
class GenerationLimit
  GUEST_DAILY_LIMIT = 3 # ゲストは IP アドレスごと
  USER_DAILY_LIMIT = 10 # ログインしているユーザーは 1 人ごと（管理者は除く）
  SITE_DAILY_LIMIT = 50 # サイト全体（Azure の費用の上限の役目）

  # 今日あと何回作れるか（count）と、0 回のときの理由（reason: :site / :guest / :user、まだ作れるなら nil）
  Remaining = Data.define(:count, :reason)

  # 自分の上限の残りと、サイト全体の残りのうち、少ないほう。管理者には自分の上限がない（#74）
  def self.remaining(user:, ip_hash:)
    today = counted_today
    site_left = SITE_DAILY_LIMIT - today.count
    return Remaining.new(count: 0, reason: :site) if site_left <= 0

    own_left = own_remaining(today, user:, ip_hash:)
    return Remaining.new(count: 0, reason: user.guest? ? :guest : :user) if own_left&.<=(0)

    Remaining.new(count: [site_left, own_left].compact.min, reason: nil)
  end

  # 上限に達していれば、その種類（:site / :guest / :user）を返す。まだ作れるなら nil
  # 表示する残りの回数とずれないよう、remaining と同じ数え方を使う
  def self.reached(user:, ip_hash:)
    remaining(user:, ip_hash:).reason
  end

  # IP アドレスを、元に戻せない形（HMAC-SHA256）に変える。鍵は Rails の secret_key_base から作る
  def self.hash_ip(ip)
    key = Rails.application.key_generator.generate_key('generation_limit/ip_hash')
    OpenSSL::HMAC.hexdigest('SHA256', key, ip.to_s)
  end

  def self.counted_today
    ImageGenerate.where(http_status: [200, ImageGenerate::PROCESSING_STATUS], created_at: Time.current.all_day)
  end

  # 自分の上限の残り。ゲストは IP アドレスごと、ログインしているユーザーは 1 人ごと。管理者は nil（上限なし）
  def self.own_remaining(today, user:, ip_hash:)
    return nil if user.admin?
    return GUEST_DAILY_LIMIT - today.where(user:, ip_hash:).count if user.guest?

    USER_DAILY_LIMIT - today.where(user:).count
  end
  private_class_method :counted_today, :own_remaining
end
