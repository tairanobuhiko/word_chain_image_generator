require 'rails_helper'

# ローマ字の続きに打てるキーを、キーボードの色で案内する（#86）
RSpec.describe 'ナビゲートモード', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def navigated_keys
    all('#keyboard-layout .key.is-navigated').map { |key| key['data-key'] }.sort
  end

  def open_menu
    find('#js-hamburger').click
  end

  it '何も打っていないときは、どのキーにも色を付けない' do
    expect(navigated_keys).to be_empty
  end

  it '「k」を打つと、続けて打てる A・I・U・E・O・Y と、「っ」になる K に色が付く' do
    find('#typing-input').send_keys('k')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 7)
    expect(navigated_keys).to eq %w[a e i k o u y]
  end

  it '「ky」まで打つと、続けて打てる A・U・O だけに色が付く' do
    find('#typing-input').send_keys('ky')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 3)
    expect(navigated_keys).to eq %w[a o u]
  end

  it 'ひらがなに変わったら（「ka」で「か」）、色が消える' do
    find('#typing-input').send_keys('ka')
    expect(page).to have_field('typing-input', with: 'か')
    expect(page).to have_no_css('#keyboard-layout .key.is-navigated')
  end

  it '画面のキーボードで押しても、同じように案内する' do
    find('.key[data-key="k"]').click
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 7)
  end

  it '色は、押す指の色の枠線と、それを薄くした背景になる' do
    find('#typing-input').send_keys('k')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 7)
    # A は左手の小指（ピンク #f48fb1）、I は右手の中指（緑 #81c784）
    styles = page.evaluate_script(<<~JS)
      ['a', 'i'].map((key) => {
        const style = getComputedStyle(document.querySelector(`#keyboard-layout .key[data-key="${key}"]`));
        return [style.borderTopColor, style.backgroundColor];
      })
    JS
    expect(styles[0][0]).to eq 'rgb(244, 143, 177)'
    expect(styles[1][0]).to eq 'rgb(129, 199, 132)'
    expect(styles.map(&:last)).to all(satisfy { |color| color != 'rgb(255, 255, 255)' })
  end

  it 'メニューのスイッチは、はじめは ON で、OFF にすると色を付けず、ON に戻すとまた付ける' do
    open_menu
    expect(page).to have_checked_field('次に打てるキーを色で表示')
    uncheck '次に打てるキーを色で表示'
    open_menu
    find('#typing-input').send_keys('k')
    sleep 0.3
    expect(navigated_keys).to be_empty

    open_menu
    check '次に打てるキーを色で表示'
    open_menu
    find('#typing-input').send_keys('y')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 3)
  end

  it '打ち途中で OFF にすると、その場で色が消える' do
    find('#typing-input').send_keys('k')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 7)
    open_menu
    uncheck '次に打てるキーを色で表示'
    expect(page).to have_no_css('#keyboard-layout .key.is-navigated')
  end

  it '「もういちど」を押すと、色が消える' do
    find('#typing-input').send_keys('k')
    expect(page).to have_css('#keyboard-layout .key.is-navigated', count: 7)
    click_on('もういちど')
    expect(page).to have_no_css('#keyboard-layout .key.is-navigated')
  end
end
