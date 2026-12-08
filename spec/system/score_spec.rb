require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'ゲームの終わりのスコア', type: :system do
  let(:user) { FactoryBot.create(:user) }

  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })
  end

  def open_game
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    # 速さの点を確かめられるように、ブラウザの時計（Date.now）を差しかえて、テストから進める
    page.execute_script('window.fakeNow = Date.now(); Date.now = () => window.fakeNow;')
  end

  # ローマ字で打ち、seconds 秒たってから Enter を押す
  def type_word(romaji, seconds)
    find('#typing-input').send_keys(romaji)
    page.execute_script("window.fakeNow += #{seconds * 1000};")
    find('#typing-input').send_keys(:enter)
  end

  # りす(2) → すいか(3) → かばん(3)。3 秒・4 秒・6 秒、打ちまちがいなし
  # → ことば 3 × 100 + 文字 8 × 10 + はやうち 2 × 50 + まちがいなし 200 = 680 点、星 1 つ
  def play_until_nn
    type_word('risu', 3)
    type_word('suika', 4)
    type_word('kabann', 6) # ローマ字入力では「ん」は nn
  end

  # りす(2) → すいか(3) → かえる(3) → るびー(3) → びん(2)。全部 1 秒、打ちまちがいなし。「ん」で終わる
  # → ことば 5 × 100 + 文字 13 × 10 + はやうち 5 × 50 + まちがいなし 200 = 1080 点
  # ゲーム終了の画面から画像を作るには、ことばが 5 つ要る（#123）
  def play_five_words_until_nn
    %w[risu suika kaeru rubi- binn].each { |word| type_word(word, 1) }
  end

  # りす(2) → すいか(3) → かえる(3) → るびー(3) → びーる(3)。全部 1 秒、打ちまちがいなし
  # → ことば 5 × 100 + 文字 14 × 10 + はやうち 5 × 50 + まちがいなし 200 = 1090 点、星 2 つ
  def play_five_words
    %w[risu suika kaeru rubi- bi-ru].each { |word| type_word(word, 1) }
  end

  context 'ログインしている場合' do
    before { sign_in user }

    it '「ん」で終わると、ポップアップに点数・星・ひとこと・内訳が出て、スコアが保存される' do
      open_game
      play_until_nn
      within('#game-over-content .game-score') do
        expect(page).to have_content('680点')
        expect(page).to have_css('.score-stars', text: '★☆☆')
        expect(page).to have_content('よくできました')
        expect(page).to have_content('ことばの数')
        expect(page).to have_content('はやうち')
        expect(page).to have_no_content('ログインすると')
      end
      expect(user.scores.pluck(:points)).to eq [680]
    end

    it '「画像生成」を押すと、画像のモーダル画面に点数が出る' do
      open_game
      play_five_words
      click_on('画像生成')
      within('#image-modal .game-score') do
        expect(page).to have_content('1090点')
        expect(page).to have_css('.score-stars', text: '★★☆')
        expect(page).to have_content('すごい！')
      end
    end

    it '打ちまちがいがあると、まちがいなしのボーナスが変わる' do
      open_game
      find('#typing-input').send_keys('xqz') # ローマ字にならない入力（NG!）
      play_five_words
      click_on('画像生成')
      within('#image-modal .game-score') do
        expect(page).to have_content('まちがい 1 回')
        expect(page).to have_content('990点')
      end
    end

    it '「ん」で終わってからポップアップで「画像生成」を押しても、スコアの保存は 1 回だけで、同じ点数が出る' do
      open_game
      play_five_words_until_nn
      expect(page).to have_css('#game-over-content .game-score', text: '1080点')
      within_game_over_popup { click_on('画像生成') }
      expect(page).to have_css('#image-modal .game-score', text: '1080点')
      expect(user.scores.count).to eq 1
    end

    it '「もういちど」で点数が消え、次のゲームのスコアがまた保存される' do
      open_game
      play_until_nn
      expect(page).to have_css('#game-over-content .game-score', text: '680点')
      within_game_over_popup { click_on('もういちど') }
      expect(page).to have_no_css('.game-score', text: '点', visible: :all)
      play_until_nn
      expect(page).to have_css('#game-over-content .game-score', text: '680点')
      expect(user.scores.count).to eq 2
    end
  end

  context 'ログインしていない（ゲスト）場合' do
    it '点数は出るが保存せず、ログインすると記録が残ることを伝える' do
      FactoryBot.create(:user, :guest)
      open_game
      play_until_nn
      within('#game-over-content .game-score') do
        expect(page).to have_content('680点')
        expect(page).to have_content('ログインすると、スコアのきろくがのこるよ')
      end
      expect(Score.count).to eq 0
    end
  end
end
