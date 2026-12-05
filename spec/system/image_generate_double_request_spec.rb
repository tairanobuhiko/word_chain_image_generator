require 'rails_helper'
require 'webmock/rspec'

RSpec.describe '画像生成の重複リクエスト防止', type: :system do
  let(:dummy_b64) { Base64.strict_encode64(File.read('public/images/test_image.jpg')) }
  let(:success_response) do
    {
      status: 200,
      body: { created: Time.now.to_i, data: [{ b64_json: dummy_b64 }] }.to_json,
      headers: { 'Content-Type' => 'application/json' }
    }
  end

  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
  end

  def enter_five_words
    visit root_path
    find('#close-how-to-play-icon').click
    %w[りす スイカ カエル ルビー ビール].each do |word|
      fill_in 'typing-input', with: word
      click_on('return')
    end
  end

  def generate_button
    find('#generate-image-button')
  end

  it '生成中はボタンが押せず、2 回押しても 1 件しか保存されない' do
    # 生成中の状態を確かめられるように、応答を 3 秒遅らせる
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(lambda { |_request|
        sleep 3
        success_response
      })
    enter_five_words
    generate_button.click
    expect(page).to have_css('#generate-image-button:disabled')
    page.execute_script("document.getElementById('generate-image-button').click()")
    expect(page).to have_content('画像をダウンロード', wait: 180)
    expect(ImageGenerate.count).to eq(1)
  end

  it '画像ができたあとは同じ単語では押せず、単語を足すと押せる' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(success_response)
    enter_five_words
    generate_button.click
    expect(page).to have_content('画像をダウンロード', wait: 180)
    expect(page).to have_css('#generate-image-button:disabled')
    click_on('とじる')
    fill_in 'typing-input', with: 'ルール'
    click_on('return')
    expect(page).to have_css('#generate-image-button:enabled')
  end

  it 'エラーで終わったときは、もう一度押せる' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
    enter_five_words
    generate_button.click
    expect(page).to have_content('sorry...', wait: 180)
    expect(page).to have_css('#generate-image-button:enabled')
  end

  it 'リスタートすると、また押せるようになる' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(success_response)
    enter_five_words
    generate_button.click
    expect(page).to have_content('画像をダウンロード', wait: 180)
    click_on('とじる')
    click_on('もういちど')
    %w[りす スイカ カエル ルビー ビール].each do |word|
      fill_in 'typing-input', with: word
      click_on('return')
    end
    expect(page).to have_css('#generate-image-button:enabled')
  end
end
