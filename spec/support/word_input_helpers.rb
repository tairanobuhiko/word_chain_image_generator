# しりとりの入力欄に単語を入れる（システムテスト用）
# ふつうのゲーム画面の入力欄は書き込めない欄（readonly）なので、fill_in では入れられない（#95）
# 貼り付けやスマホの OS のキーボードで入ったときと同じように、入力欄の値を直接入れる。Enter はテストの側で押す
module WordInputHelpers
  def put_word(word)
    page.execute_script("document.getElementById('typing-input').value = arguments[0]", word)
  end
end

RSpec.configure do |config|
  config.include WordInputHelpers, type: :system
end
