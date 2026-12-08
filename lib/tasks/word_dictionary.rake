# しりとりで、存在しないことばを弾くための辞書の読みの一覧を作る（#113）
# MeCab の辞書 IPAdic（https://github.com/taku910/mecab/tree/master/mecab-ipadic）の CSV から、
# 名詞と、地名・組織などの固有名詞の読み（カタカナ）だけを取り出す。人名・動詞・形容詞などは入れない
# 使い方: bin/rails word_dictionary:build IPADIC_DIR=IPAdic の CSV を置いたフォルダ
# 手で足す単語（vendor/dictionary/extra_words.txt）は書き換えない
namespace :word_dictionary do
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
