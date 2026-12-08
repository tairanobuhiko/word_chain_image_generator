require 'rails_helper'

# しりとりの時間制限（#119）。1 つの単語ごとに数え、時間切れでゲーム終了。メニューの「しりとりの決まり」で選ぶ（はじめは「なし」）
RSpec.describe 'しりとりの時間制限', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    use_fake_clock
  end

  # 何秒も待たずに確かめられるように、ブラウザの時計（Date.now）を差しかえて、テストから進める
  def use_fake_clock
    page.execute_script('window.fakeNow = Date.now(); Date.now = () => window.fakeNow;')
  end

  def advance_seconds(seconds)
    page.execute_script("window.fakeNow += #{seconds * 1000};")
  end

  def type_word(romaji)
    find('#typing-input').send_keys(romaji)
  end

  def press_enter
    find('#typing-input').send_keys(:enter)
  end

  def choose_time_limit(label)
    open_menu
    select label, from: '時間制限'
    close_menu
  end

  it 'メニューで時間制限を選べ、はじめは「なし」。選べるのは なし・10秒・30秒・60秒' do
    open_menu
    expect(page).to have_select('時間制限', selected: 'なし', options: %w[なし 10秒 30秒 60秒])
  end

  it '「なし」のときは残りの時間を出さず、時間がたってもゲームは終わらない' do
    expect(page).to have_no_css('#time-limit')
    type_word('risu')
    advance_seconds(120)
    press_enter
    expect(page).to have_css('#word-chain-status-container .word-item', text: 'りす')
    expect(page).to have_no_css('#game-over-popup', visible: true)
  end

  it '時間制限を選ぶと、タイムの隣に残りの時間が出て、最初の文字を打ってから減る' do
    choose_time_limit('10秒')
    expect(page).to have_css('#typing-time + #time-limit', text: 'のこり: 10秒')
    advance_seconds(5)
    expect(page).to have_css('#time-limit', text: 'のこり: 10秒') # 打つ前は減らない
    type_word('r')
    advance_seconds(4)
    expect(page).to have_css('#time-limit', text: 'のこり: 6秒')
  end

  it '単語を足すと、残りの時間が戻る' do
    choose_time_limit('10秒')
    type_word('risu')
    advance_seconds(7)
    press_enter
    expect(page).to have_css('#word-chain-status-container .word-item', text: 'りす')
    expect(page).to have_css('#time-limit', text: 'のこり: 10秒')
  end

  it '残り 3 秒からは、残りの時間のバッジを赤にする' do
    choose_time_limit('10秒')
    type_word('r')
    advance_seconds(6)
    expect(page).to have_css('#time-limit:not(.is-urgent)', text: 'のこり: 4秒')
    advance_seconds(1)
    expect(page).to have_css('#time-limit.is-urgent', text: 'のこり: 3秒')
  end

  it '時間切れになると、「時間切れ！」のゲーム終了の画面が出て、タイムも止まる' do
    choose_time_limit('10秒')
    type_word('risu')
    advance_seconds(3)
    press_enter
    expect(page).to have_css('#word-chain-status-container .word-item', text: 'りす')
    type_word('su')
    advance_seconds(10)
    expect(page).to have_css('#game-over-popup', visible: true)
    expect(page).to have_css('#game-over-message', text: '時間切れ！')
    stopped = find('#typing-time').text
    advance_seconds(5)
    sleep 0.5
    expect(find('#typing-time').text).to eq stopped
  end

  it '「ん」で終わったときのゲーム終了の画面は、今までどおりの言葉' do
    choose_time_limit('60秒')
    type_word('mikann')
    press_enter
    expect(page).to have_css('#game-over-message', text: '最後の文字が「ん」で終わってるよ！')
  end

  it '選んだ時間制限は、同じタブの中では読み込み直しても覚えている' do
    choose_time_limit('30秒')
    visit root_path
    open_menu
    expect(page).to have_select('時間制限', selected: '30秒')
    close_menu
    expect(page).to have_css('#time-limit', text: 'のこり: 30秒')
  end
end
