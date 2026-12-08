# しりとりで、存在しないことばを弾くための辞書（#113、#124）
# 読みの一覧は 3 つの辞書から取り出した名詞の読み（人名は入れない）。合わせて使う
# - word_readings.txt: IPAdic（地名・組織などの固有名詞も）
# - jmdict_readings.txt: JMdict（新しめのカタカナのことばや略語が多い）
# - sudachi_readings.txt: SudachiDict small（今も更新されている。商品名なども）
# 作り方は lib/tasks/word_dictionary.rake。辞書の出どころと決まりは vendor/dictionary/README.md
# 辞書にないけれど使いたいことばは、手で足す単語のファイル（vendor/dictionary/extra_words.txt）に書く。辞書を作り直しても消えない
class WordDictionary
  PATHS = %w[word_readings.txt jmdict_readings.txt sudachi_readings.txt].map do |name|
    Rails.root.join('vendor/dictionary', name)
  end.freeze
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

  # 3 つの辞書の読み（重なりを除いて 33 万件ほど）と、手で足す単語を、はじめて使うときに読み込む
  def self.readings
    @readings ||= PATHS.each_with_object(Set.new) { |path, set| set.merge(File.readlines(path, chomp: true)) }
                       .merge(extra_readings)
  end

  # 手で足す単語。1 行 1 語で、ひらがなでもカタカナでもよい。「#」で始まる行・空の行・かな以外の行は読まない
  def self.extra_readings
    return [] unless File.exist?(EXTRA_PATH)

    File.readlines(EXTRA_PATH, chomp: true).map(&:strip).grep(KANA_WORD).map { |word| to_katakana(word) }
  end
  private_class_method :to_katakana, :compound?, :readings, :extra_readings
end
