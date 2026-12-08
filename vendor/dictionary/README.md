# しりとりの辞書

しりとりで、存在しないことばを弾くための辞書の読みの一覧（#113、#124）。
`app/models/word_dictionary.rb` が、ここにある一覧を合わせて使う。

## ファイル

| ファイル | 出どころ | 取り出したもの | 決まり |
|---|---|---|---|
| `word_readings.txt` | [IPAdic](https://github.com/taku910/mecab/tree/master/mecab-ipadic)（NAIST） | 名詞と、地名・組織などの固有名詞の読み（人名は入れない） | `COPYING_IPADIC` |
| `jmdict_readings.txt` | [JMdict](https://www.edrdg.org/wiki/index.php/JMdict-EDICT_Dictionary_Project)（EDRDG） | 名詞の見出しの読み | CC BY-SA 4.0（`COPYING_JMDICT`） |
| `sudachi_readings.txt` | [SudachiDict](https://github.com/WorksApplications/SudachiDict) small（Works Applications） | 名詞の読み（人名は入れない） | Apache License 2.0（`LICENSE_SUDACHIDICT`） |
| `extra_words.txt` | 手で足す単語 | 辞書にないけれど使いたいことば | — |

- 出典は、利用規約のページ（`app/views/games/term_of_service.erb` の「使っている辞書」）にも書いている。JMdict は、使うサイトに出典とリンクを書く決まり
- `jmdict_readings.txt` は JMdict から取り出したものなので、JMdict と同じ CC BY-SA 4.0 で配る

## 辞書を新しくする手順

JMdict の決まりでは、データを最新の版で定期的に新しくする手順が要る。月に 1 回ほど、次の手順で新しくする。

1. 辞書の元のファイルを取ってくる
   - JMdict: http://ftp.edrdg.org/pub/Nihongo/JMdict_e.gz
   - SudachiDict small: http://sudachi.s3-website-ap-northeast-1.amazonaws.com/sudachidict-raw/v0 の、いちばん新しい `small_lex.zip`（中の `small_lex.csv`）
   - IPAdic は更新が止まっているので、作り直さなくてよい
2. 読みの一覧を作り直す
   ```
   bin/rails word_dictionary:build_jmdict JMDICT_PATH=取ってきた JMdict_e.gz
   bin/rails word_dictionary:build_sudachi SUDACHI_CSV=取ってきた small_lex.csv
   ```
3. 辞書のテストを流して、でたらめの例が通るようになっていないかを確かめる
   ```
   bundle exec rspec spec/models/word_dictionary_spec.rb
   ```
4. コミットして公開する（`extra_words.txt` は書き換わらない）
