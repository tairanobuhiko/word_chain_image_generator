class CreateScores < ActiveRecord::Migration[8.0]
  def change
    # しりとりのスコア（#5）。ログインしている人の分だけ保存し、マイページの履歴に出す
    create_table :scores do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :points, null: false
      t.integer :stars, null: false
      t.integer :word_count, null: false # つないだ単語の数
      t.integer :char_count, null: false # 単語の文字の数の合計
      t.integer :fast_word_count, null: false # 5 秒以内に打てた単語の数
      t.integer :miss_count, null: false # 打ちまちがい（ローマ字にならない入力）の回数
      t.timestamps
    end
    add_index :scores, %i[user_id created_at]
  end
end
