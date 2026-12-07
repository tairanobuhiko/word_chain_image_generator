require 'rails_helper'

# スマホでメニューの項目が画面より長いとき、メニューの中だけをスクロールして、いちばん下の項目まで押せる（#103）
# ヘッドレス Chrome は幅 500px より狭くならないので、幅 390px・高さ 600px の iframe の中で開いて確かめる
RSpec.describe 'ハンバーガーメニューのスクロール', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    page.execute_script(<<~JS)
      document.body.innerHTML = '<iframe id="phone" src="/" style="width: 390px; height: 600px;"></iframe>';
    JS
  end

  def menu_metrics
    page.evaluate_script(<<~JS)
      (() => {
        const menu = document.querySelector('.js-nav-area');
        return { scroll: menu.scrollHeight, client: menu.clientHeight, height: menu.getBoundingClientRect().height,
                 viewport: window.innerHeight };
      })()
    JS
  end

  it 'メニューの項目が画面より長いとき、いちばん下の「ゆかいな曲」までスクロールして押せる' do
    within_frame('phone') do
      find('#js-hamburger', wait: 10)
      open_menu
      metrics = menu_metrics
      expect(metrics['scroll']).to be > metrics['client'] # 項目が枠より長い（スクロールが要る）

      page.execute_script("document.querySelector('.js-nav-area').scrollTop = 99999")
      bottom = page.evaluate_script(<<~JS)
        document.querySelector('input[name="waitingSound"][value="raise"]').getBoundingClientRect().bottom
      JS
      expect(bottom).to be <= metrics['viewport']

      choose 'ゆかいな曲'
      expect(page).to have_checked_field('ゆかいな曲')
    end
  end

  it 'メニューの高さは、見えている画面の高さと同じ' do
    within_frame('phone') do
      find('#js-hamburger', wait: 10)
      open_menu
      metrics = menu_metrics
      expect(metrics['height']).to eq metrics['viewport']
    end
  end

  it 'メニューの中をスクロールしても、後ろのゲーム画面まで動かない' do
    within_frame('phone') do
      find('#js-hamburger', wait: 10)
      open_menu
      overscroll = page.evaluate_script("getComputedStyle(document.querySelector('.js-nav-area')).overscrollBehaviorY")
      expect(overscroll).to eq 'contain'
    end
  end
end
