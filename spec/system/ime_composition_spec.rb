require 'rails_helper'

# かな入力モード（日本語 IME が ON）で打っても、変換中の文字が何度も入らない（#93）
# 本物の IME はテストで動かせないので、「IME の変換中」の印を付けたキーの合図をページの中で作って送る
RSpec.describe 'かな入力モード（IME の変換中）', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  # IME の変換中のキーの合図を、入力欄に送る。keyCode はコンストラクタで渡せないので、あとから付ける
  def send_ime_keydown(key, is_composing: true, key_code: 229)
    page.execute_script(<<~JS, key, is_composing, key_code)
      const [key, isComposing, keyCode] = arguments;
      const event = new KeyboardEvent('keydown', { key, isComposing, bubbles: true, cancelable: true });
      Object.defineProperty(event, 'keyCode', { get: () => keyCode });
      document.getElementById('typing-input').dispatchEvent(event);
    JS
  end

  def input_value
    page.evaluate_script("document.getElementById('typing-input').value")
  end

  it '変換中の文字キー（isComposing）では、入力欄に書き足さない' do
    send_ime_keydown('a')
    send_ime_keydown('i')
    expect(input_value).to eq ''
  end

  it '変換の始まりのキー（keyCode 229 で、文字として伝わる）でも、入力欄に書き足さない' do
    send_ime_keydown('k', is_composing: false)
    send_ime_keydown('a', is_composing: false)
    expect(input_value).to eq ''
    expect(page).to have_no_content('NG!')
  end

  it 'キーの名前が Process のときも、入力欄に書き足さない' do
    send_ime_keydown('Process')
    expect(input_value).to eq ''
  end

  it '変換を確定する Enter では、単語を足さない' do
    page.execute_script("document.getElementById('typing-input').value = 'りす'")
    send_ime_keydown('Enter')
    expect(page).to have_no_css('#word-chain-status-container .word-item')
    expect(input_value).to eq 'りす'
  end

  it '変換中の space（漢字への変換）では、かなを切り替えない' do
    page.execute_script("document.getElementById('typing-input').value = 'りす'")
    send_ime_keydown(' ')
    expect(input_value).to eq 'りす'
  end

  it '変換中のキーでは、タイムを数え始めない' do
    send_ime_keydown('a')
    expect(page).to have_css('#typing-time', text: 'タイム: 0秒')
  end

  it '英字モード（変換中ではないキー）は、今までどおりローマ字をひらがなに変える' do
    find('#typing-input').send_keys('risu')
    expect(input_value).to eq 'りす'
  end
end
