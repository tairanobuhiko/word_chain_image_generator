require 'rails_helper'

# 辞書にないことばを弾く決まりを、メニューのスイッチで付け外しする（#113）。はじめは ON
# しりとりの決まり（つながるか、1 文字）を先に確かめ、そのあとで辞書を確かめる。辞書の確かめは「ん」で終わる確かめより先
RSpec.describe '辞書にないことばを弾く決まり', type: :system do
  before do
    allow(WordDictionary).to receive(:include?).and_call_original # ふだんは「いつもある」に差しかえている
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

  it 'メニューにスイッチがあり、はじめは ON になっている' do
    open_menu
    expect(page).to have_checked_field('辞書にない言葉禁止')
  end

  it 'ON のとき、辞書にないことばは足さずに知らせる' do
    type_word('ringopa')
    expect(page).to have_css('#feedback-message.is-shown[data-kind="rule"]', text: 'じしょに ない ことばかも？')
    expect(chain_words).to be_empty
  end

  it 'ON のとき、辞書にあることばと、辞書のことば 2 つに分けられることばは足せる' do
    type_word('ringo')
    expect(page).to have_content('現在の単語数: 1')
    type_word('gorira')
    expect(page).to have_content('現在の単語数: 2')
    type_word('rakkosyo-')
    expect(chain_words).to eq %w[りんご ごりら らっこしょー]
  end

  it 'ON のとき、しりとりがつながらないことばには、辞書より先に「〇から始めてね！」を出す' do
    type_word('ringo')
    expect(page).to have_content('現在の単語数: 1')
    type_word('aiue')
    expect(page).to have_css('#feedback-message.is-shown', text: '「ご」から始めてね！')
  end

  it 'ON のとき、辞書にない「ん」で終わることばは弾き、ゲームは終わらない' do
    type_word('zupezonn')
    expect(page).to have_css('#feedback-message.is-shown', text: 'じしょに ない ことばかも？')
    expect(page).to have_no_css('#game-over-popup', visible: true)
  end

  it 'OFF にすると、辞書にないことばも足せる。同じタブの中では読み込み直しても覚えている' do
    open_menu
    uncheck '辞書にない言葉禁止'
    close_menu
    type_word('ringopa')
    expect(chain_words).to eq %w[りんごぱ]

    visit root_path
    open_menu
    expect(page).to have_unchecked_field('辞書にない言葉禁止')
  end
end
