# しりとりで、存在しないことばを弾くための辞書（#113）
# 読みの一覧（vendor/dictionary/word_readings.txt）は、IPAdic の名詞と、地名・組織などの固有名詞の読み（人名は入れない）
# 作り方は lib/tasks/word_dictionary.rake。IPAdic の決まりは vendor/dictionary/COPYING_IPADIC
class WordDictionary
  PATH = Rails.root.join('vendor/dictionary/word_readings.txt')
  KANA_WORD = /\A[ぁ-ゖァ-ヺー]+\z/
  # つなぎのことばを 2 つに分けるとき、短い方は 2 文字以上、長い方は 3 文字以上
  # かな 2 文字の組み合わせはほとんどが何かのことばなので、「2 文字＋2 文字」を通すと 4 文字のでたらめの 18% が通ってしまう
  MIN_PART_LENGTH = 2
  MIN_LONGER_PART_LENGTH = 3

  # 辞書にあることばか。辞書のことば 2 つに分けられるつなぎのことば（いるか＋しょー、ねこ＋ぱんち）も通す
  def self.include?(word)
    return false unless word.is_a?(String) && word.match?(KANA_WORD)

    reading = word.tr('ぁ-ゖ', 'ァ-ヶ')
    readings.include?(reading) || compound?(reading)
  end

  def self.compound?(reading)
    (MIN_PART_LENGTH..(reading.length - MIN_PART_LENGTH)).any? do |index|
      next false if [index, reading.length - index].max < MIN_LONGER_PART_LENGTH

      readings.include?(reading[0, index]) && readings.include?(reading[index..])
    end
  end

  # 14 万件ほどの読みを、はじめて使うときに読み込む
  def self.readings
    @readings ||= Set.new(File.readlines(PATH, chomp: true))
  end
  private_class_method :compound?, :readings
end
