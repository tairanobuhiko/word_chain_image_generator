# しりとりのスコア（#5）。点数の計算はここだけで行う（画面は打った記録を送り、点数はサーバーで出す）
class Score < ApplicationRecord
  WORD_POINTS = 100 # 単語 1 つあたり
  CHAR_POINTS = 10 # 文字 1 つあたり
  FAST_WORD_SECONDS = 5 # この秒数以内に打てた単語は「はやうち」
  FAST_WORD_POINTS = 50 # はやうちの単語 1 つあたり
  NO_MISS_POINTS = 200 # 打ちまちがい 0 回
  FEW_MISS_POINTS = 100 # 打ちまちがい 1〜2 回（3 回以上はボーナスなし。減点はしない）
  FEW_MISS_MAX = 2
  STAR_THRESHOLDS = { 3 => 1500, 2 => 800 }.freeze # 星の数 => その星に必要な点数。足りなければ星 1 つ
  MESSAGES = { 1 => 'よくできました', 2 => 'すごい！', 3 => 'さいこう！' }.freeze

  belongs_to :user

  # word_seconds は、秒数が分かった単語の秒数の配列（分からない単語は入っていないか、nil）
  def self.calculate(word_count:, char_count:, word_seconds:, miss_count:)
    fast_word_count = word_seconds.count { |seconds| seconds && seconds <= FAST_WORD_SECONDS }
    breakdown = [
      { label: 'ことばの数', detail: "#{word_count} × #{WORD_POINTS}", points: word_count * WORD_POINTS },
      { label: '文字の数', detail: "#{char_count} × #{CHAR_POINTS}", points: char_count * CHAR_POINTS },
      { label: 'はやうち', detail: "#{fast_word_count} × #{FAST_WORD_POINTS}", points: fast_word_count * FAST_WORD_POINTS }
    ]
    breakdown << accuracy_bonus(miss_count) if miss_count <= FEW_MISS_MAX
    points = breakdown.sum { |item| item[:points] }
    stars = STAR_THRESHOLDS.find { |_stars, threshold| points >= threshold }&.first || 1
    { points:, stars:, message: MESSAGES.fetch(stars), breakdown:, fast_word_count: }
  end

  def self.record(user:, word_count:, char_count:, word_seconds:, miss_count:)
    result = calculate(word_count:, char_count:, word_seconds:, miss_count:)
    create!(user:, word_count:, char_count:, miss_count:, **result.slice(:points, :stars, :fast_word_count))
  end

  def self.accuracy_bonus(miss_count)
    if miss_count.zero?
      { label: 'まちがいなし', detail: '', points: NO_MISS_POINTS }
    else
      { label: "まちがい #{miss_count} 回", detail: '', points: FEW_MISS_POINTS }
    end
  end
  private_class_method :accuracy_bonus
end
