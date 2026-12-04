require 'rails_helper'
require 'webmock/rspec'

RSpec.describe '画像生成の開始', type: :system do
  before do
    user = FactoryBot.create(:user)
    sign_in user
    driven_by(:selenium_chrome_headless)

    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(
        status: 200,
        body: { created: Time.now.to_i, data: [{ b64_json: dummy_b64 }] }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )
  end

  context 'CSRF の確認が有効な場合' do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it '画面からは今までどおり画像生成できる' do
      visit root_path
      find('#close-how-to-play-icon').click
      %w[りす スイカ カエル ルビー ビール].each do |word|
        fill_in 'typing-input', with: word
        click_on('return')
      end
      click_on('画像生成')
      expect(page).to have_content('画像をダウンロード', wait: 180)
      expect(ImageGenerate.count).to eq(1)
    end
  end

  context 'Azure の安全チェックで止められた場合' do
    it '子どもに分かる言葉が出て、もう一度押せる' do
      stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
        .to_return(status: 400, body: { error: { code: 'moderation_blocked' } }.to_json,
                   headers: { 'Content-Type' => 'application/json' })
      visit root_path
      find('#close-how-to-play-icon').click
      %w[りす スイカ カエル ルビー ビール].each do |word|
        fill_in 'typing-input', with: word
        click_on('return')
      end
      click_on('画像生成')
      expect(page).to have_content('うまく絵にできなかったよ', wait: 180)
      expect(page).to have_no_content('ステータスコード')
      expect(page).to have_css('#generate-image-button:enabled')
    end
  end

  context '画像生成をリクエストできる場合' do
    it '単語が5つ以上登録されていれば画像生成リクエストができる' do
      visit root_path
      find('#close-how-to-play-icon').click
      fill_in 'typing-input', with: 'りす'
      click_on('return')
      fill_in 'typing-input', with: 'スイカ'
      click_on('return')
      fill_in 'typing-input', with: 'カエル'
      click_on('return')
      fill_in 'typing-input', with: 'ルビー'
      click_on('return')
      fill_in 'typing-input', with: 'ビール'
      click_on('return')
      expect(page).to have_button('画像生成', disabled: false)
      click_on('画像生成')
      expect(page).to have_content('画像をダウンロード', wait: 180)
      expect(ImageGenerate.count).to eq(1)
    end

    it '単語が5つ未満の場合でもゲームオーバーになれば画像生成リクエストができる' do
      visit root_path
      find('#close-how-to-play-icon').click
      click_on('R')
      click_on('I')
      click_on('S')
      click_on('U')
      click_on('return')
      click_on('S')
      click_on('U')
      click_on('I')
      click_on('K')
      click_on('A')
      click_on('return')
      click_on('K')
      click_on('A')
      click_on('E')
      click_on('R')
      click_on('U')
      click_on('return')
      click_on('R')
      click_on('U')
      click_on('B')
      click_on('I')
      click_on('-')
      click_on('return')
      click_on('B')
      click_on('I')
      click_on('-')
      click_on('R')
      click_on('U')
      click_on('return')
      expect(page).to have_button('画像生成', disabled: false)
      click_on('画像生成')
      expect(page).to have_content('画像をダウンロード', wait: 180)
      expect(ImageGenerate.count).to eq(1)
    end
  end

  context '画像生成をリクエストできない場合' do
    it '単語が5つ未満の場合はゲームオーバーでない限り画像生成できない' do
      visit root_path
      find('#close-how-to-play-icon').click
      fill_in 'typing-input', with: 'りす'
      click_on('return')
      fill_in 'typing-input', with: 'スイカ'
      click_on('return')
      fill_in 'typing-input', with: 'カエル'
      click_on('return')
      fill_in 'typing-input', with: 'ルビー'
      click_on('return')
      expect(page).to have_button('画像生成', disabled: true)
    end
  end
end
