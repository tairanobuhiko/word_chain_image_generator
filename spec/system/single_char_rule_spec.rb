require 'rails_helper'

# 1 文字のことば（め、き、メ、ん、ー、っ など）を使えなくする決まりを、メニューのスイッチで付け外しする（#89）
# はじめは ON（使えない）。前の単語の最後の文字から始まるかを先に確かめ、そのあとで 1 文字かを確かめる
RSpec.describe '1 文字のことばを使えなくする決まり', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def type_word(romaji)
    find('#typing-input').send_keys(romaji, :enter)
  end

  def chain_words
    all('#word-chain-status-container .word-item', minimum: 0).map { |node| node.text.lines.first.strip }
  end

  def turn_off_rule
    open_menu
    uncheck '1 文字のことばを使えなくする'
    close_menu
  end

  it 'メニューにスイッチがあり、はじめは ON になっている' do
    open_menu
    expect(page).to have_checked_field('1 文字のことばを使えなくする')
  end

  it 'ON のとき、1 文字のことばは足さずに知らせる' do
    type_word('me')
    expect(page).to have_css('#feedback-message.is-shown[data-kind="rule"]', text: '1 文字のことばは つかえないよ！')
    expect(page).to have_content('現在の単語数: 0')
  end

  it 'ON のとき、しりとりがつながる 1 文字のことばも足さない' do
    type_word('ringo')
    type_word('go')
    expect(page).to have_css('#feedback-message.is-shown', text: '1 文字のことばは つかえないよ！')
    expect(page).to have_content('現在の単語数: 1')
  end

  it 'ON のときも、つながらない 1 文字のことばには「〇から始めてね！」を出す（先にしりとりの決まりを確かめる）' do
    type_word('ringo')
    type_word('a')
    expect(page).to have_css('#feedback-message.is-shown', text: '「ご」から始めてね！')
  end

  it 'ON のとき、「ん」1 文字は 1 文字として弾き、ゲームは終わらない' do
    type_word('nn')
    expect(page).to have_css('#feedback-message.is-shown', text: '1 文字のことばは つかえないよ！')
    expect(page).to have_no_css('#game-over-popup', visible: true)
    expect(page).to have_content('現在の単語数: 0')
  end

  it 'ON のとき、カタカナ 1 文字・「ー」・小さい文字 1 文字も弾く' do
    find('#typing-input').send_keys('me')
    find('.key[data-key="space"]').click # ひらがなをカタカナにする
    expect(find('#typing-input').value).to eq 'メ'
    find('#typing-input').send_keys(:enter)
    expect(page).to have_css('#feedback-message.is-shown', text: '1 文字のことばは つかえないよ！')

    %w[- xtu xya].each do |romaji|
      type_word(romaji)
      expect(page).to have_css('#feedback-message.is-shown', text: '1 文字のことばは つかえないよ！')
    end
    expect(page).to have_content('現在の単語数: 0')
  end

  it 'ON のときも、2 文字のことば（きゃ）は使える' do
    type_word('kya')
    expect(page).to have_content('現在の単語数: 1')
  end

  it 'OFF にすると、1 文字のことばも今までどおり使える' do
    turn_off_rule
    type_word('me')
    expect(page).to have_content('現在の単語数: 1')
    expect(chain_words).to eq ['め']
  end

  it 'OFF にしたことは、同じタブの中では読み込み直しても覚えている' do
    turn_off_rule
    visit root_path
    open_menu
    expect(page).to have_unchecked_field('1 文字のことばを使えなくする')
    close_menu
    type_word('me')
    expect(page).to have_content('現在の単語数: 1')
  end

  it 'キーボードだけで切り替えられる（スペースキーで ON / OFF）' do
    open_menu
    field = find_field('1 文字のことばを使えなくする')
    field.send_keys(:space)
    expect(page).to have_unchecked_field('1 文字のことばを使えなくする')
    field.send_keys(:space)
    expect(page).to have_checked_field('1 文字のことばを使えなくする')
  end

  it '「あそびかた」に、この決まりの説明がある' do
    find('#show-how-to-play').click
    expect(page).to have_css('#how-to-play-content', text: '1 文字のことばは使えません。右上のメニューで切り替えられます。')
  end
end
