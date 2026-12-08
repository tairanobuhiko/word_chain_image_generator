require 'rails_helper'

# しりとりのお題（#121）。メニューで ON にすると、ゲームの始めと「もういちど」のたびにお題を 1 つランダムに出す（はじめは OFF）
# お題は目標として見せるだけで、合わないことばも弾かない
RSpec.describe 'しりとりのお題', type: :system do
  let(:themes) { %w[どうぶつ たべもの くだもの やさい のりもの むし うみのいきもの おしごと いえにあるもの がっこうにあるもの] }

  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def turn_on_theme
    open_menu
    check 'お題を出す'
    close_menu
  end

  def shown_theme
    find('#word-theme').text.delete_prefix('おだい: ')
  end

  it 'メニューにスイッチがあり、はじめは OFF で、お題は出ない' do
    open_menu
    expect(page).to have_unchecked_field('お題を出す')
    close_menu
    expect(page).to have_no_css('#word-theme')
  end

  it 'ON にすると、単語数のバッジの下・しりとりフィールドの上に、一覧のお題が 1 つ出る' do
    turn_on_theme
    expect(page).to have_css('#word-theme', text: /\Aおだい: /)
    expect(themes).to include(shown_theme)
    position = page.evaluate_script(<<~JS)
      (() => {
        const theme = document.getElementById('word-theme').getBoundingClientRect();
        return theme.top >= document.getElementById('word-count').getBoundingClientRect().bottom &&
          theme.bottom <= document.getElementById('word-chain-status').getBoundingClientRect().top;
      })()
    JS
    expect(position).to be true
  end

  it 'お題に合わないことばも、弾かずに足せる（目標として見せるだけ）' do
    turn_on_theme
    find('#typing-input').send_keys('ringo', :enter)
    expect_chain_words(%w[りんご])
  end

  it '「もういちど」のたびに、お題をランダムに選び直す' do
    turn_on_theme
    page.execute_script('Math.random = () => 0')
    click_on('もういちど')
    expect(page).to have_css('#word-theme', text: 'おだい: どうぶつ')
    page.execute_script('Math.random = () => 0.99')
    click_on('もういちど')
    expect(page).to have_css('#word-theme', text: 'おだい: がっこうにあるもの')
  end

  it 'OFF に戻すと、お題は消える。ON は、同じタブの中では読み込み直しても覚えている' do
    turn_on_theme
    visit root_path
    expect(page).to have_css('#word-theme', text: /\Aおだい: /)
    open_menu
    uncheck 'お題を出す'
    close_menu
    expect(page).to have_no_css('#word-theme')
  end
end
