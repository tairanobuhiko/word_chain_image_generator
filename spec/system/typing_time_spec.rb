require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'タイピングのタイム', type: :system do
  before do
    sign_in FactoryBot.create(:user)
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

  def word_times
    all('#word-chain-status-container .word-time').map(&:text)
  end

  it '打つ前は 0 秒で、時間がたっても数えない' do
    expect(page).to have_css('#typing-time', text: 'タイム: 0秒')
    advance_seconds(5)
    sleep 0.5
    expect(page).to have_css('#typing-time', text: 'タイム: 0秒')
  end

  it '手元のキーボードで最初の文字を打つと、1 秒ずつ数え上げる' do
    type_word('r')
    advance_seconds(5)
    expect(page).to have_css('#typing-time', text: 'タイム: 5秒')
    advance_seconds(1)
    expect(page).to have_css('#typing-time', text: 'タイム: 6秒')
  end

  it '画面のキーボードで最初の文字を押しても、数え始める' do
    find('.key[data-key="r"]').click
    advance_seconds(3)
    expect(page).to have_css('#typing-time', text: 'タイム: 3秒')
  end

  it 'Enter で単語が足されると、その単語を何秒で打てたかが単語の下に出る' do
    type_word('risu')
    advance_seconds(3)
    press_enter
    type_word('suika')
    advance_seconds(4)
    press_enter
    expect(page).to have_css('#word-chain-status-container .word-item', text: 'すいか')
    expect(word_times).to eq %w[3秒 4秒]
  end

  it 'しりとりの決まりに合わず単語が足されなかったときは、区切らずに次の単語まで数え続ける' do
    type_word('risu')
    advance_seconds(2)
    press_enter
    type_word('kaeru')
    advance_seconds(3)
    press_enter
    type_word('suika')
    advance_seconds(2)
    press_enter
    # 単語を足すのは、辞書を確かめたあと（#113）なので、足し終わるのを待ってから確かめる
    expect(page).to have_css('#word-chain-status-container .word-time', count: 2)
    expect(word_times).to eq %w[2秒 5秒]
  end

  it '「ん」で終わると、タイムが止まる' do
    type_word('mikann') # ローマ字入力では「ん」は nn と打つ
    advance_seconds(4)
    press_enter
    expect(page).to have_css('#game-over-popup', visible: :visible)
    advance_seconds(10)
    sleep 0.5
    expect(page).to have_css('#typing-time', text: 'タイム: 4秒')
  end

  it '「画像生成」を押すと、タイムが止まる' do
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    %w[risu suika kaeru rubi- bi-ru].each do |word|
      type_word(word)
      advance_seconds(1)
      press_enter
    end
    click_on('画像生成')
    expect(page).to have_css('#image-modal img', wait: 60)
    click_on('とじる')
    advance_seconds(10)
    sleep 0.5
    expect(page).to have_css('#typing-time', text: 'タイム: 5秒')
  end

  it '「もういちど」で 0 秒に戻り、また最初の文字から数え始める' do
    type_word('risu')
    advance_seconds(3)
    press_enter
    click_on('もういちど')
    expect(page).to have_css('#typing-time', text: 'タイム: 0秒')
    expect(word_times).to be_empty
    type_word('k')
    advance_seconds(2)
    expect(page).to have_css('#typing-time', text: 'タイム: 2秒')
  end

  it 'メニューの中で押したキーでは、数え始めない' do
    find('#js-hamburger').click
    find_field('タイピングの音を鳴らす').send_keys('r')
    advance_seconds(3)
    sleep 0.5
    expect(page).to have_css('#typing-time', text: 'タイム: 0秒')
  end

  it '狭い画面でも、単語数とタイムが横にはみ出さない' do
    page.current_window.resize_to(500, 900)
    overflow = page.evaluate_script(<<~JS)
      document.getElementById('typing-time').getBoundingClientRect().right - window.innerWidth
    JS
    expect(overflow).to be <= 0
  end
end
