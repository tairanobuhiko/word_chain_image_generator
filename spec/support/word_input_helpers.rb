# しりとりの入力欄に単語を入れ、しりとりフィールドの単語を確かめる（システムテスト用）
# ふつうのゲーム画面の入力欄は書き込めない欄（readonly）なので、fill_in では入れられない（#95）
# 貼り付けやスマホの OS のキーボードで入ったときと同じように、入力欄の値を直接入れる。Enter はテストの側で押す
module WordInputHelpers
  def put_word(word)
    page.execute_script("document.getElementById('typing-input').value = arguments[0]", word)
  end

  # しりとりフィールドの単語が words と同じになるかを確かめる
  # 単語は辞書を確かめてから足す（#113）ので、すぐには出ない。数がそろうまで待ってから、中身を比べる
  def expect_chain_words(words)
    items = '#word-chain-status-container .word-item'
    expect(page).to have_css(items, count: words.size)
    expect(all(items, minimum: 0).map { |node| node.text.lines.first.strip }).to eq words
  end
end

RSpec.configure do |config|
  config.include WordInputHelpers, type: :system
end
