# 画像生成の 1 日の回数の上限。「1 日」は日本時間の 0 時で切り替わる（config.time_zone = "Tokyo"）
# 数えるのは、画像ができたものと生成中のものだけ。失敗した生成は数えない（#59）
class GenerationLimit
  GUEST_DAILY_LIMIT = 3 # ゲストは IP アドレスごと
  USER_DAILY_LIMIT = 10 # ログインしているユーザーは 1 人ごと（管理者は除く）
  SITE_DAILY_LIMIT = 50 # サイト全体（Azure の費用の上限の役目）

  # 上限に達していれば、その種類（:site / :guest / :user）を返す。まだ作れるなら nil
  def self.reached(user:, ip_hash:)
    today = counted_today
    return :site if today.count >= SITE_DAILY_LIMIT
    return nil if user.admin?

    if user.guest?
      :guest if today.where(user:, ip_hash:).count >= GUEST_DAILY_LIMIT
    elsif today.where(user:).count >= USER_DAILY_LIMIT
      :user
    end
  end

  # IP アドレスを、元に戻せない形（HMAC-SHA256）に変える。鍵は Rails の secret_key_base から作る
  def self.hash_ip(ip)
    key = Rails.application.key_generator.generate_key('generation_limit/ip_hash')
    OpenSSL::HMAC.hexdigest('SHA256', key, ip.to_s)
  end

  def self.counted_today
    ImageGenerate.where(http_status: [200, ImageGenerate::PROCESSING_STATUS], created_at: Time.current.all_day)
  end
  private_class_method :counted_today
end
