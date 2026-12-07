require 'rails_helper'

# 画面を開くと service worker が登録される（#104）。中身は何もしないが、古い Android の Chrome でも「アプリをインストール」が出やすくなる
RSpec.describe 'PWA の service worker', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
  end

  it 'ゲーム画面を開くと、サイト全体（/）を受け持つ service worker が登録される' do
    visit root_path
    scope = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      navigator.serviceWorker.ready.then((registration) => done(registration.scope));
    JS
    expect(URI(scope).path).to eq '/'
  end

  # Chrome の開発者向けの機能で、アプリとしてインストールできるかを Chrome 自身に聞く
  it 'Chrome が、アプリとしてインストールできると判断する（アプリ情報にも誤りがない）' do
    visit root_path
    page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      navigator.serviceWorker.ready.then(() => done(true));
    JS
    browser = page.driver.browser
    expect(browser.execute_cdp('Page.getAppManifest')['errors']).to be_empty
    expect(browser.execute_cdp('Page.getInstallabilityErrors')['installabilityErrors']).to be_empty
  end
end
