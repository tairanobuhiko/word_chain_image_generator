require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'できた画像を見せるモーダル画面', type: :system do
  let(:dummy_b64) { Base64.strict_encode64(File.read('public/images/test_image.jpg')) }
  let(:success_response) do
    { status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json, headers: { 'Content-Type' => 'application/json' } }
  end

  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(success_response)
  end

  # 「動きを減らす」設定はブラウザに残り、続けて流れるほかのテストにも効いてしまうので、毎回元に戻す
  after do
    page.driver.browser.execute_cdp('Emulation.setEmulatedMedia', features: [])
  end

  def enter_five_words
    visit root_path
    find('#close-how-to-play-icon').click
    %w[りす スイカ カエル ルビー ビール].each do |word|
      put_word(word)
      click_on('return')
    end
  end

  def generate_image
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal img', wait: 180)
  end

  def modal_open?
    page.evaluate_script("document.getElementById('image-modal').open")
  end

  # 画面の中に収まっているか（スクロールせずに見えるか）
  def inside_viewport?(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const rect = document.querySelector('#{selector}').getBoundingClientRect();
        return rect.top >= 0 && rect.left >= 0 && rect.bottom <= window.innerHeight && rect.right <= window.innerWidth;
      })()
    JS
  end

  it '「画像生成」を押すとすぐにモーダル画面が開き、その中で生成中の印が出る' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(lambda { |_request|
      sleep 3
      success_response
    })
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal .loader')
    expect(modal_open?).to be true
  end

  it '画像ができると、モーダル画面の中に画像と、ダウンロード・共有・とじるのボタンが出る' do
    generate_image
    within('#image-modal') do
      expect(page).to have_button('画像をダウンロード')
      expect(page).to have_button('X (Twitter) で共有')
      expect(page).to have_button('とじる')
    end
    expect(inside_viewport?('#image-modal img')).to be true
  end

  it '画像は、ふわっと大きくなるアニメーションで出る' do
    generate_image
    animation = page.evaluate_script("getComputedStyle(document.querySelector('#image-modal img')).animationName")
    expect(animation).to eq 'image-modal-pop'
  end

  it '「とじる」で閉じられる' do
    generate_image
    click_on('とじる')
    expect(page).to have_no_css('#image-modal[open]')
  end

  it '「とじる」は、キーボードの space でも押せる' do
    generate_image
    find_button('とじる').send_keys(:space)
    expect(page).to have_no_css('#image-modal[open]')
  end

  it 'Esc キーで閉じられる' do
    generate_image
    find('#image-modal').send_keys(:escape)
    expect(page).to have_no_css('#image-modal[open]')
  end

  it 'モーダル画面の外側を押すと閉じられる' do
    generate_image
    page.driver.browser.action.move_to_location(5, 5).click.perform
    expect(page).to have_no_css('#image-modal[open]')
  end

  it '閉じたあとも「画像を見る」で開き直せる' do
    generate_image
    click_on('とじる')
    click_on('画像を見る')
    expect(page).to have_css('#image-modal[open] img')
  end

  it '失敗したときの言葉が、スクロールせずにモーダル画面の中で見える' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 400, body: { error: { code: 'moderation_blocked' } }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal', text: 'うまく絵にできなかったよ', wait: 180)
    expect(inside_viewport?('#image-modal .error-message')).to be true
    expect(page).to have_no_button('画像をダウンロード')
  end

  it 'モーダル画面が開いている間は、キーを打ってもしりとりの入力に入らない' do
    generate_image
    find('#image-modal').send_keys('ka')
    expect(find('#typing-input', visible: :all).value).to eq ''
  end

  it 'ゲーム終了のポップアップから「画像生成」を押しても、同じモーダル画面で見られる' do
    visit root_path
    find('#close-how-to-play-icon').click
    %w[りす すいか かえる るびー びん].each do |word| # ことばが 5 つないと、画像を作れない（#123）
      put_word(word)
      click_on('return')
    end
    within_game_over_popup { click_on('画像生成') }
    expect(page).to have_css('#image-modal[open] img', wait: 180)
  end

  it 'ゲーム終了のポップアップから開いたモーダル画面で Enter を押しても、ゲームがやり直しにならない' do
    visit root_path
    find('#close-how-to-play-icon').click
    %w[りす すいか かえる るびー びん].each do |word| # ことばが 5 つないと、画像を作れない（#123）
      put_word(word)
      click_on('return')
    end
    within_game_over_popup { click_on('画像生成') }
    expect(page).to have_css('#image-modal[open] img', wait: 180)
    find('#image-modal').send_keys(:enter)
    expect(page).to have_css('#word-chain-status-container', text: 'びん')
  end

  it '「もういちど」を押すと、前の画像と「画像を見る」が消える' do
    generate_image
    click_on('とじる')
    click_on('もういちど')
    expect(page).to have_no_button('画像を見る')
    expect(page).to have_no_css('#image-modal img', visible: :all)
  end

  it '動きを減らす設定の人には、アニメーションを付けない' do
    page.driver.browser.execute_cdp('Emulation.setEmulatedMedia',
                                    features: [{ name: 'prefers-reduced-motion', value: 'reduce' }])
    generate_image
    animation = page.evaluate_script("getComputedStyle(document.querySelector('#image-modal img')).animationName")
    expect(animation).to eq 'none'
  end

  it '狭い画面でも、画像とボタンが画面からはみ出さない' do
    page.current_window.resize_to(500, 800)
    generate_image
    expect(inside_viewport?('#image-modal img')).to be true
    expect(inside_viewport?('#image-modal .image-modal-buttons')).to be true
  end
end
