require 'rails_helper'
require 'webmock/rspec'

# 画像生成ボタンの上（今日あと何回作れるかの上）で画風を選べる。できた画像のモーダル画面と詳細ページに、画風の名前を出す（#111）
RSpec.describe '画風を選ぶ', type: :system do
  let(:endpoint) { ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT') }
  let(:dummy_b64) { Base64.strict_encode64(File.read('public/images/test_image.jpg')) }

  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    stub_request(:post, endpoint).to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                                            headers: { 'Content-Type' => 'application/json' })
  end

  def open_game
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  it '画像生成ボタンの上に「えのふんいき」の選ぶ欄があり、はじめは「おまかせ」' do
    open_game
    expect(page).to have_select('えのふんいき', selected: 'おまかせ')
    options = all('#image-style option').map(&:text)
    expect(options).to eq %w[おまかせ ブロックの世界 ドット絵のゲーム リアル まんが えほん いろえんぴつ ねんどの人形 ステンドグラス うちゅう パステルのゆめ]
    below = page.evaluate_script(<<~JS)
      document.getElementById('image-style').getBoundingClientRect().bottom <=
        document.getElementById('generate-image-button').getBoundingClientRect().top
    JS
    expect(below).to be true
  end

  it '選ぶ欄の文字は、真ん中にそろえる' do
    open_game
    align = page.evaluate_script(<<~JS)
      (() => { const style = getComputedStyle(document.getElementById('image-style')); return [style.textAlign, style.textAlignLast]; })()
    JS
    expect(align).to eq %w[center center]
  end

  it '選んだ画風で画像を作り、モーダル画面に「えのふんいき: まんが」と出す' do
    open_game
    %w[りす スイカ カエル ルビー ビール].each do |word|
      put_word(word)
      click_on('return')
    end
    select 'まんが', from: 'えのふんいき'
    click_on('画像生成')
    expect(page).to have_css('#image-modal img', wait: 180)
    expect(page).to have_css('#image-modal .image-style-note', text: 'えのふんいき: まんが')
    # 画像の横ではなく、下に出る（画像の入れ物は横に並べる作りなので、入れ物の中に入れると横に出てしまった）
    below_image = page.evaluate_script(<<~JS)
      document.querySelector('#image-modal .image-style-note').getBoundingClientRect().top >=
        document.querySelector('#image-modal img').getBoundingClientRect().bottom
    JS
    expect(below_image).to be true
    manga_prompt = ImageStyle.find('manga').prompt
    expect(a_request(:post, endpoint).with { |request| JSON.parse(request.body)['prompt'].end_with?(manga_prompt) })
      .to have_been_made
  end

  it '詳細ページに、画風の名前を出す（画風の記録がない前の画像では出さない）' do
    styled = FactoryBot.create(:image_generate, image_style: 'ehon')
    visit Rails.application.routes.url_helpers.image_path(styled)
    expect(page).to have_css('.image-style-note', text: 'えのふんいき: えほん')

    old = FactoryBot.create(:image_generate, image_style: nil)
    visit Rails.application.routes.url_helpers.image_path(old)
    expect(page).to have_no_css('.image-style-note')
  end
end
