require 'rails_helper'
require 'webmock/rspec'

# ゲーム終了の画面の「画像生成」も、ゲーム画面と同じく、ことばが 5 つ以上のときだけ押せる（#123）
# 時間切れ（#119）で 0 個のときや、「ん」で終わって 5 つ未満のときは、押せなくして、わけを出す
RSpec.describe 'ゲーム終了の画面の画像生成', type: :system do
  let(:min_words_note) { 'ことばを 5 こ つなぐと 画像を つくれるよ' }

  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    image = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: image }] }.to_json, headers: { 'Content-Type' => 'application/json' })
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def enter_words(*words)
    words.each do |word|
      put_word(word)
      click_on('return')
    end
  end

  it '時間切れで、ことばが 1 つもないときは押せず、わけを出す' do
    open_menu
    select '10秒', from: '時間制限'
    close_menu
    page.execute_script('window.fakeNow = Date.now(); Date.now = () => window.fakeNow;')
    find('#typing-input').send_keys('r')
    page.execute_script('window.fakeNow += 11000;')
    within_game_over_popup do
      expect(page).to have_css('#generate-image-after-game:disabled')
      expect(page).to have_css('#game-over-note', text: min_words_note)
    end
  end

  it '「ん」で終わって、ことばが 5 つ未満のときも押せず、わけを出す' do
    enter_words('みかん')
    within_game_over_popup do
      expect(page).to have_css('#generate-image-after-game:disabled')
      expect(page).to have_css('#game-over-note', text: min_words_note)
    end
  end

  it '「ん」で終わって、ことばが 5 つのときは、今までどおり押せて画像を作れる' do
    enter_words('りす', 'すいか', 'かえる', 'るびー', 'びん')
    within_game_over_popup do
      expect(page).to have_css('#generate-image-after-game:not(:disabled)')
      expect(page).to have_no_css('#game-over-note', visible: true)
      click_on('画像生成')
    end
    expect(page).to have_css('#image-modal[open] img', wait: 60)
  end
end
