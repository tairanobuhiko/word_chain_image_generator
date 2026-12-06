require 'rails_helper'

RSpec.describe '効果音の ON / OFF をメニューで切り替える', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
  end

  # 「あそびかた」は、ブラウザで初めてゲーム画面を開いたときだけ、ページの JS が動いてから出る。重いときは遅れるので長めに待つ
  def open_game
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def open_menu
    find('#js-hamburger').click
  end

  # 鳴らした音を数えられるように、音を鳴らす処理を記録に置きかえる
  def record_sounds
    page.execute_script(<<~JS)
      window.playedSounds = [];
      HTMLMediaElement.prototype.play = function () {
        window.playedSounds.push(this.src);
        return Promise.resolve();
      };
    JS
  end

  def typing_sounds
    page.evaluate_script('window.playedSounds').count { |src| src.include?('typing_se') }
  end

  it 'キーボードの直下に、効果音の切り替えの画像がない' do
    open_game
    expect(page).to have_no_css('#se-toggle-image', visible: :all)
  end

  it '手の絵が、キーボードのすぐ下にある' do
    open_game
    gap = page.evaluate_script(<<~JS)
      document.getElementById('finger-guide').getBoundingClientRect().top -
        document.getElementById('keyboard-layout').getBoundingClientRect().bottom
    JS
    expect(gap).to be < 30
  end

  it 'メニューに効果音の切り替えがあり、はじめは ON になっている' do
    open_game
    open_menu
    expect(page).to have_checked_field('タイピングの音を鳴らす')
  end

  it 'メニューで OFF にすると、キーを打ってもタイピングの音が鳴らない' do
    open_game
    record_sounds
    open_menu
    uncheck 'タイピングの音を鳴らす'
    open_menu
    find('.key[data-key="k"]').click
    expect(typing_sounds).to eq 0
  end

  it 'ON に戻すと、また鳴る' do
    open_game
    record_sounds
    open_menu
    uncheck 'タイピングの音を鳴らす'
    check 'タイピングの音を鳴らす'
    open_menu
    find('.key[data-key="k"]').click
    expect(typing_sounds).to eq 1
  end

  it 'キーボードだけで切り替えられ、そのキーはしりとりの入力に入らない' do
    open_game
    open_menu
    find_field('タイピングの音を鳴らす').send_keys(:space)
    expect(page).to have_unchecked_field('タイピングの音を鳴らす')
    expect(find('#typing-input', visible: :all).value).to eq ''
  end

  it 'ゲーム画面以外のメニューにもあり、そこで切り替えた状態がゲーム画面に引き継がれる' do
    visit images_gallery_path
    open_menu
    uncheck 'タイピングの音を鳴らす'
    click_on 'トップページ'
    find('#close-how-to-play-icon', wait: 10).click
    open_menu
    expect(page).to have_unchecked_field('タイピングの音を鳴らす')
  end

  # 画面の準備（turbo:load）より先に切り替えられても、取りこぼさない。CI で準備より先に操作されて落ちたため
  it '画面の準備ができる前に切り替えても、OFF が取りこぼされない' do
    visit images_gallery_path
    open_menu
    # 準備の前の状態をまねる: 処理の付いていない新しいスイッチに置きかえて OFF にし、そのあとで準備の合図を出す
    page.execute_script(<<~JS)
      const old = document.getElementById('se-toggle');
      const fresh = old.cloneNode(true);
      old.replaceWith(fresh);
      fresh.click();
      document.dispatchEvent(new Event('turbo:load'));
    JS
    expect(page).to have_unchecked_field('タイピングの音を鳴らす')
    expect(page.evaluate_script("sessionStorage.getItem('seEnabled')")).to eq 'false'
  end

  it '同じタブで読み込み直しても OFF のままで、新しいタブで開くと ON に戻る' do
    open_game
    open_menu
    uncheck 'タイピングの音を鳴らす'
    visit root_path
    open_menu
    expect(page).to have_unchecked_field('タイピングの音を鳴らす')

    # 新しいタブでは、前のタブで「あそびかた」を見ているので出ない
    page.driver.browser.switch_to.new_window(:tab)
    visit root_path
    open_menu
    expect(page).to have_checked_field('タイピングの音を鳴らす')
  end

  it '「あそびかた」の説明が、メニューで切り替えることを伝えている' do
    open_game
    find('#show-how-to-play').click
    expect(page).to have_content('効果音のON/OFFは、右上のメニューで切り替えられます')
    expect(page).to have_no_content('スピーカーアイコン')
  end
end
