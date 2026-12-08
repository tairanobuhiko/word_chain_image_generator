# しりとりで、存在しないことばを弾くための辞書の読みの一覧を作る（#113、#124）
# どの辞書も、名詞（人名を除く）の読み（カタカナ）だけを取り出す。動詞・形容詞などは入れない
# 手で足す単語（vendor/dictionary/extra_words.txt）は書き換えない。辞書の出どころと決まりは vendor/dictionary/README.md
module WordDictionaryReadings
  KATAKANA = /\A[ァ-ヶー]+\z/

  def self.write(name, readings)
    File.write(Rails.root.join("vendor/dictionary/#{name}"), "#{readings.sort.join("\n")}\n")
    puts "#{name}: 読み #{readings.size} 件"
  end
end

namespace :word_dictionary do
  # JMdict（https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project）。名詞の見出しの読み（かな）
  # 使い方: bin/rails word_dictionary:build_jmdict JMDICT_PATH=JMdict_e.gz を置いた場所
  desc 'JMdict から、辞書の読みの一覧（vendor/dictionary/jmdict_readings.txt）を作る'
  task :build_jmdict do
    require 'zlib'
    xml = Zlib::GzipReader.open(ENV.fetch('JMDICT_PATH'), &:read).force_encoding('UTF-8')
    readings = xml.scan(%r{<entry>(.*?)</entry>}m).flatten.each_with_object(Set.new) do |entry, set|
      next unless entry.match?(%r{<pos>&n(-[a-z]+)?;</pos>})

      entry.scan(%r{<reb>(.*?)</reb>}).flatten.each do |reb|
        reading = reb.tr('ぁ-ゖ', 'ァ-ヶ')
        set << reading if reading.match?(WordDictionaryReadings::KATAKANA)
      end
    end
    WordDictionaryReadings.write('jmdict_readings.txt', readings)
  end
end

namespace :word_dictionary do
  # SudachiDict small（https://github.com/WorksApplications/SudachiDict）。名詞（人名を除く）の読み
  # 使い方: bin/rails word_dictionary:build_sudachi SUDACHI_CSV=small_lex.csv を置いた場所
  desc 'SudachiDict small から、辞書の読みの一覧（vendor/dictionary/sudachi_readings.txt）を作る'
  task :build_sudachi do
    require 'csv'
    readings = Set.new
    CSV.foreach(ENV.fetch('SUDACHI_CSV'), liberal_parsing: true) do |row|
      next unless row[5] == '名詞' && row[7] != '人名'

      readings << row[11] if row[11]&.match?(WordDictionaryReadings::KATAKANA)
    end
    WordDictionaryReadings.write('sudachi_readings.txt', readings)
  end
end

namespace :word_dictionary do
  # MeCab の辞書 IPAdic（https://github.com/taku910/mecab/tree/master/mecab-ipadic）の CSV。名詞と、地名・組織などの固有名詞
  # 使い方: bin/rails word_dictionary:build IPADIC_DIR=IPAdic の CSV を置いたフォルダ
  desc 'IPAdic の CSV から、辞書の読みの一覧（vendor/dictionary/word_readings.txt）を作る'
  task :build do
    require 'csv'
    dir = ENV.fetch('IPADIC_DIR')
    files = %w[Noun Noun.adjv Noun.adverbal Noun.verbal Noun.number Noun.others Noun.demonst Noun.nai
               Noun.proper Noun.place Noun.org]
    readings = files.each_with_object(Set.new) do |name, set|
      CSV.foreach(File.join(dir, "#{name}.csv"), encoding: 'EUC-JP:UTF-8', liberal_parsing: true) do |row|
        reading = row[11]
        set << reading if reading&.match?(/\A[ァ-ヶー]+\z/)
      end
    end
    File.write(Rails.root.join('vendor/dictionary/word_readings.txt'), "#{readings.sort.join("\n")}\n")
    puts "読み #{readings.size} 件"
  end
end
