require 'rails_helper'
require 'webmock/rspec'

RSpec.describe '画像の生成中に出す言葉', type: :system do
  let(:dummy_b64) { Base64.strict_encode64(File.read('public/images/test_image.jpg')) }
  let(:success_response) do
    { status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json, headers: { 'Content-Type' => 'application/json' } }
  end

  before do
    sign_in FactoryBot.create(:user)
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
  end

  # 生成中の画面を確かめられるように、Azure の応答を遅らせる
  def stub_slow_azure(seconds, response = success_response)
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(lambda { |_request|
      sleep seconds
      response
    })
  end

  def start_generating
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    %w[りす スイカ カエル ルビー ビール].each do |word|
      fill_in 'typing-input', with: word
      click_on('return')
    end
    click_on('画像生成')
  end

  it '生成中は、モーダル画面に回る印と一緒に、言葉と待ち時間の目安が出る' do
    stub_slow_azure(5)
    start_generating
    within('#image-modal') do
      expect(page).to have_css('.loader')
      expect(page).to have_css('.generating-message', text: '絵をかいているよ')
      expect(page).to have_content('秒くらいかかるよ')
    end
  end

  it '待っている間に、言葉が入れ替わる' do
    stub_slow_azure(12)
    start_generating
    first_message = find('#image-modal .generating-message').text
    expect(page).to have_no_css('#image-modal .generating-message', exact_text: first_message, wait: 8)
    expect(page).to have_css('#image-modal .generating-message')
  end

  it '読み上げソフトに、生成中であることが伝わる' do
    stub_slow_azure(5)
    start_generating
    expect(page).to have_css('#image-modal [role="status"]', text: '秒くらいかかるよ')
  end

  it '画像ができると、言葉が消えて画像に切り替わる' do
    stub_slow_azure(1)
    start_generating
    expect(page).to have_css('#image-modal img', wait: 60)
    expect(page).to have_no_css('#image-modal .generating-message')
    expect(page).to have_no_content('秒くらいかかるよ')
  end

  it '失敗すると、言葉が消えて失敗の言葉に切り替わる' do
    stub_slow_azure(1, { status: 500, body: '' })
    start_generating
    expect(page).to have_css('#image-modal .error-message', wait: 60)
    expect(page).to have_no_css('#image-modal .generating-message')
  end

  it '画像ができたあとは、言葉の入れ替えが止まり、画像が消されない' do
    stub_slow_azure(1)
    start_generating
    expect(page).to have_css('#image-modal img', wait: 60)
    sleep 5
    expect(page).to have_css('#image-modal img')
    expect(page).to have_no_css('#image-modal .generating-message')
  end
end
