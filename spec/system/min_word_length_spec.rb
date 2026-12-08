require 'rails_helper'

# 「〇文字以上」しばり（#120）。決めた文字数より短いことばを弾く。メニューの「しりとりの決まり」で選ぶ（はじめは「なし」）
# 文字は書いた文字の数で数える（小さい字や「ー」も 1 文字。1文字禁止 #89 と同じ）
RSpec.describe '〇文字以上しばり', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def type_word(romaji)
    find('#typing-input').send_keys(romaji, :enter)
  end

  def choose_min_length(label)
    open_menu
    select label, from: '文字数しばり'
    close_menu
  end

  it 'メニューで選べ、はじめは「なし」。選べるのは なし・2〜5 文字以上' do
    open_menu
    expect(page).to have_select('文字数しばり', selected: 'なし', options: %w[なし 2文字以上 3文字以上 4文字以上 5文字以上])
  end

  it '「なし」のときは、短いことばも今までどおり使える' do
    type_word('kame')
    expect_chain_words(%w[かめ])
  end

  it '3 文字以上のとき、2 文字のことばは足さずに知らせ、3 文字のことばは足せる' do
    choose_min_length('3文字以上')
    type_word('kame')
    expect(page).to have_css('#feedback-message.is-shown[data-kind="rule"]', text: '3 文字いじょうの ことばを つかってね！')
    expect_chain_words([])
    type_word('kamera')
    expect_chain_words(%w[かめら])
  end

  it '小さい字や「ー」も 1 文字と数える（4 文字以上で、きゃべつ は通り、らっぱ は弾く）' do
    choose_min_length('4文字以上')
    type_word('rappa')
    expect(page).to have_css('#feedback-message.is-shown', text: '4 文字いじょうの ことばを つかってね！')
    type_word('kyabetu')
    expect_chain_words(%w[きゃべつ])
  end

  it 'しりとりがつながらないことばには、先に「〇から始めてね！」を出す' do
    choose_min_length('5文字以上')
    type_word('ringogari')
    expect_chain_words(%w[りんごがり])
    type_word('ka')
    expect(page).to have_css('#feedback-message.is-shown', text: '「り」から始めてね！')
  end

  it '選んだ文字数しばりは、同じタブの中では読み込み直しても覚えている' do
    choose_min_length('3文字以上')
    visit root_path
    open_menu
    expect(page).to have_select('文字数しばり', selected: '3文字以上')
    close_menu
    type_word('kame')
    expect(page).to have_css('#feedback-message.is-shown', text: '3 文字いじょうの ことばを つかってね！')
  end
end
