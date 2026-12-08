# しりとりで、存在しないことばを弾くための辞書（#113）
# 読みの一覧（vendor/dictionary/word_readings.txt）は、IPAdic の名詞と、地名・組織などの固有名詞の読み（人名は入れない）
# 作り方は lib/tasks/word_dictionary.rake。IPAdic の決まりは vendor/dictionary/COPYING_IPADIC
# 辞書にないけれど使いたいことばは、手で足す単語のファイル（vendor/dictionary/extra_words.txt）に書く。辞書を作り直しても消えない
class WordDictionary
  PATH = Rails.root.join('vendor/dictionary/word_readings.txt')
  EXTRA_PATH = Rails.root.join('vendor/dictionary/extra_words.txt')
  KANA_WORD = /\A[ぁ-ゖァ-ヺー]+\z/
  # つなぎのことばを 2 つに分けるとき、短い方は 2 文字以上、長い方は 3 文字以上
  # かな 2 文字の組み合わせはほとんどが何かのことばなので、「2 文字＋2 文字」を通すと 4 文字のでたらめの 18% が通ってしまう
  MIN_PART_LENGTH = 2
  MIN_LONGER_PART_LENGTH = 3

  # 辞書にあることばか。辞書のことば 2 つに分けられるつなぎのことば（いるか＋しょー、ねこ＋ぱんち）も通す
  def self.include?(word)
    return false unless word.is_a?(String) && word.match?(KANA_WORD)

    reading = to_katakana(word)
    readings.include?(reading) || compound?(reading)
  end

  def self.to_katakana(word)
    word.tr('ぁ-ゖ', 'ァ-ヶ')
  end

  def self.compound?(reading)
    (MIN_PART_LENGTH..(reading.length - MIN_PART_LENGTH)).any? do |index|
      next false if [index, reading.length - index].max < MIN_LONGER_PART_LENGTH

      readings.include?(reading[0, index]) && readings.include?(reading[index..])
    end
  end

  # 14 万件ほどの読みと、手で足す単語を、はじめて使うときに読み込む
  def self.readings
    @readings ||= Set.new(File.readlines(PATH, chomp: true)).merge(extra_readings)
  end

  # 手で足す単語。1 行 1 語で、ひらがなでもカタカナでもよい。「#」で始まる行・空の行・かな以外の行は読まない
  def self.extra_readings
    return [] unless File.exist?(EXTRA_PATH)

    File.readlines(EXTRA_PATH, chomp: true).map(&:strip).grep(KANA_WORD).map { |word| to_katakana(word) }
  end
  private_class_method :to_katakana, :compound?, :readings, :extra_readings
end
