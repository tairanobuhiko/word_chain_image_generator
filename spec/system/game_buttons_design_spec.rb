require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'ゲーム画面のボタンのデザイン', type: :system do
  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    visit root_path
    find('#close-how-to-play-icon').click
  end

  # マウスを乗せたときの色や、色が切り替わる途中の値を拾わないように、マウスを左上へ逃がして少し待ってから測る
  def style_of(selector, property)
    page.driver.browser.action.move_to_location(0, 0).perform
    sleep 0.3
    page.evaluate_script("getComputedStyle(document.querySelector('#{selector}')).#{property}")
  end

  def enter_five_words
    %w[りす スイカ カエル ルビー ビール].each do |word|
      fill_in 'typing-input', with: word
      click_on('return')
    end
  end

  it 'ボタンは角が丸く、指で押しやすい高さ（44px 以上）がある' do
    %w[#generate-image-button #restart-game-always].each do |selector|
      expect(style_of(selector, 'borderRadius').to_f).to be > 0
      expect(style_of(selector, 'height').to_f).to be >= 44
    end
  end

  it '「画像生成」は、ほかのボタンと見分けがつく色になる' do
    enter_five_words
    expect(style_of('#generate-image-button', 'backgroundColor'))
      .not_to eq(style_of('#restart-game-always', 'backgroundColor'))
  end

  it '押せないときは、押せるときと違う色になる' do
    disabled_color = style_of('#generate-image-button', 'backgroundColor')
    enter_five_words
    expect(page).to have_css('#generate-image-button:enabled')
    expect(style_of('#generate-image-button', 'backgroundColor')).not_to eq(disabled_color)
  end

  it '画像ができたあとに出るボタンも、同じデザインになる' do
    enter_five_words
    click_on('画像生成')
    expect(page).to have_content('画像をダウンロード', wait: 180)
    %w[.download-button .share-button].each do |selector|
      expect(style_of(selector, 'borderRadius')).to eq(style_of('#restart-game-always', 'borderRadius'))
      expect(style_of(selector, 'backgroundColor')).to eq(style_of('#restart-game-always', 'backgroundColor'))
    end
  end

  it 'ボタンが 4 つ並んでも、ボタンの並びが横にはみ出さない' do
    page.current_window.resize_to(500, 900)
    enter_five_words
    click_on('画像生成')
    expect(page).to have_content('画像をダウンロード', wait: 180)
    overflow = page.evaluate_script(
      "(() => { const c = document.querySelector('.button-container'); return c.scrollWidth - c.clientWidth; })()"
    )
    expect(overflow).to be <= 0
  end

  it 'ソフトキーボードのキーには、新しいボタンのデザインが付かない' do
    expect(page).to have_no_css('.key.game-button')
  end
end
