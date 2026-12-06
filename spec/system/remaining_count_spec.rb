require 'rails_helper'
require 'webmock/rspec'

RSpec.describe '今日あと何回画像を作れるか', type: :system do
  let(:user) { FactoryBot.create(:user) }

  before do
    sign_in user
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
  end

  # 画像の添付なしで、今日の画像生成の記録をまとめて作る
  def create_records(count, user:)
    now = Time.current
    rows = Array.new(count) do
      { user_id: user.id, word_chain: 'りす,すいか', prompt: 'squirrel', http_status: 200,
        generate_model: 'gpt-image-1.5', created_at: now, updated_at: now }
    end
    ImageGenerate.insert_all(rows)
  end

  def open_game
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def enter_five_words
    %w[りす スイカ カエル ルビー ビール].each do |word|
      fill_in 'typing-input', with: word
      click_on('return')
    end
  end

  it '「画像生成」ボタンのすぐ上に、今日あと何回作れるかが出る' do
    create_records(3, user:)
    open_game
    expect(page).to have_css('#remaining-count', text: '今日あと 7 回つくれるよ')
    gap = page.evaluate_script(<<~JS)
      document.getElementById('generate-image-button').getBoundingClientRect().top -
        document.getElementById('remaining-count').getBoundingClientRect().bottom
    JS
    expect(gap).to be_between(0, 30)
  end

  it '画像ができると、その場で 1 回減る' do
    open_game
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal img', wait: 60)
    click_on('とじる')
    expect(page).to have_css('#remaining-count', text: '今日あと 9 回つくれるよ')
  end

  it '失敗したときは、減らない' do
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
    open_game
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal .error-message', wait: 60)
    click_on('とじる')
    expect(page).to have_css('#remaining-count', text: '今日あと 10 回つくれるよ')
  end

  it '最後の 1 回を使うと、もう作れないと出て、「画像生成」ボタンが押せなくなる' do
    create_records(9, user:)
    open_game
    enter_five_words
    click_on('画像生成')
    expect(page).to have_css('#image-modal img', wait: 60)
    click_on('とじる')
    fill_in 'typing-input', with: 'ルール'
    click_on('return')
    expect(page).to have_css('#remaining-count', text: '今日はもうつくれないよ')
    expect(page).to have_css('#generate-image-button:disabled')
  end

  it '自分の上限に達しているときは、最初から「画像生成」ボタンが押せない' do
    create_records(10, user:)
    open_game
    expect(page).to have_css('#remaining-count', text: '今日はもうつくれないよ。また明日あそんでね')
    enter_five_words
    expect(page).to have_css('#generate-image-button:disabled')
  end

  it 'サイト全体の上限に達しているときは、理由を分けて出す' do
    create_records(50, user: FactoryBot.create(:user))
    open_game
    expect(page).to have_css('#remaining-count', text: '今日はみんなでたくさん作ったので、おしまい')
  end

  it '上限に達しているときは、「ん」で終わったときのポップアップの「画像生成」も押せない' do
    create_records(10, user:)
    open_game
    fill_in 'typing-input', with: 'みかん'
    click_on('return')
    expect(page).to have_css('#generate-image-after-game:disabled')
  end
end
