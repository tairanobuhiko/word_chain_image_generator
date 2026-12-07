require 'rails_helper'

# 「NG!」や「〇から始めてね！」の知らせを、キーボードの上の方に重ねて出す（#88）
# 打ちまちがいは typo（赤）、しりとりの決まりは rule（オレンジ）。出ている間もキー入力を受け付ける
RSpec.describe 'キーボードの上の知らせ', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def type_word(romaji)
    find('#typing-input').send_keys(romaji, :enter)
  end

  def rect(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const r = document.querySelector('#{selector}').getBoundingClientRect();
        return { top: r.top, bottom: r.bottom, left: r.left, right: r.right, height: r.height };
      })()
    JS
  end

  it 'ローマ字にならない入力では、キーボードの中に「NG!」が打ちまちがいの色で出る' do
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#keyboard-container #feedback-message.is-shown[data-kind="typo"]', text: 'NG!')
  end

  it 'しりとりの決まりに合わないと、キーボードの中に「〇から始めてね！」が決まりの色で出る' do
    type_word('ringo')
    type_word('kame')
    expect(page).to have_css('#keyboard-container #feedback-message.is-shown[data-kind="rule"]', text: '「ご」から始めてね！')
  end

  it '同じ単語をもう一度使うと、「もう使われたフレーズだよ！」が決まりの色で出る' do
    type_word('ringo')
    type_word('gorira')
    type_word('ringo')
    expect(page).to have_css('#feedback-message.is-shown[data-kind="rule"]', text: 'もう使われたフレーズだよ！')
  end

  it '知らせは、キーボードの上の方に重なって出る' do
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    message = rect('#feedback-message')
    keyboard = rect('#keyboard-layout')
    expect(message['top']).to be >= keyboard['top']
    expect(message['bottom']).to be < keyboard['top'] + (keyboard['height'] / 2)
  end

  it '知らせが出ても、キーボードと入力欄の位置が動かない' do
    before_keyboard = rect('#keyboard-layout')
    before_input = rect('#typing-input')
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    expect(rect('#keyboard-layout')['top']).to eq before_keyboard['top']
    expect(rect('#typing-input')['top']).to eq before_input['top']
  end

  it '知らせが出ている間も、手元のキーボードで打てる' do
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    find('#typing-input').send_keys('ka')
    expect(find('#typing-input').value).to eq 'か'
  end

  it '知らせは押す操作を吸い取らず、下にある画面のキーを押せる' do
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    under = page.evaluate_script(<<~JS)
      (() => {
        const r = document.getElementById('feedback-message').getBoundingClientRect();
        const target = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
        return target.id === 'feedback-message' ? 'feedback-message' : (target.closest('#keyboard-layout') ? 'keyboard' : target.tagName);
      })()
    JS
    expect(under).to eq 'keyboard'
  end

  # 時間はブラウザの中で測る。テストの側の sleep だけで測ると、全テストのように重いときにずれて落ちる
  # 2 つめの知らせは、1 つめのタイマーが動く前に出す。あとから出すと、前のタイマーが新しい知らせを消す不具合を見落とす
  it '続けて知らせが出ると、前の知らせは消え、新しい知らせが 2 秒出続ける' do
    type_word('ringo')
    type_word('kame')
    expect(page).to have_css('#feedback-message.is-shown', text: '「ご」から始めてね！')
    page.execute_script('window.firstFeedbackSeenAt = performance.now()') # 1 つめの知らせの 2 秒は、ここまでに数え始めている
    sleep 0.8
    find('#typing-input').send_keys('xqz')
    expect(find('#feedback-message')).to have_text(/\ANG!\z/) # 前の知らせは残らず、入れかわる
    second_after = page.evaluate_script('performance.now() - window.firstFeedbackSeenAt')
    expect(second_after).to be < 1800 # 1 つめのタイマーが動く前に、2 つめが出ている

    # 1 つめの知らせの 2 秒が過ぎるまで待ってから確かめる。前の知らせのタイマーが、新しい知らせを消していない
    shown = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      const check = () => {
        if (performance.now() < window.firstFeedbackSeenAt + 2100) return setTimeout(check, 20);
        const message = document.getElementById('feedback-message');
        done([message.classList.contains('is-shown'), message.textContent]);
      };
      check();
    JS
    expect(shown).to eq [true, 'NG!']
  end

  it '2 秒たつと知らせは消える' do
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    expect(page).to have_no_css('#feedback-message.is-shown', wait: 4)
  end

  it '読み上げソフトに伝わるよう、role="status" と aria-live を付けている' do
    expect(page).to have_css('#feedback-message[role="status"][aria-live="polite"]', visible: :all)
  end

  # 透明から始めると、出た直後の知らせを読めない（ページの文字を読むテストも見落とす）
  it 'ふくらむ動きは、透明から始めない' do
    frames = page.evaluate_script(<<~JS)
      (() => {
        for (const sheet of document.styleSheets) {
          let rules;
          try { rules = [...sheet.cssRules]; } catch (e) { continue; }
          const rule = rules.find((r) => r.type === CSSRule.KEYFRAMES_RULE && r.name === 'feedbackPop');
          if (rule) return [...rule.cssRules].map((frame) => frame.style.opacity);
        }
        return null;
      })()
    JS
    expect(frames).not_to be_nil
    expect(frames).to all(satisfy { |opacity| opacity.empty? || opacity == '1' })
  end

  it '動きを減らす設定の人には、ふくらむアニメーションをしない' do
    page.driver.browser.execute_cdp('Emulation.setEmulatedMedia',
                                    features: [{ name: 'prefers-reduced-motion', value: 'reduce' }])
    find('#typing-input').send_keys('xqz')
    expect(page).to have_css('#feedback-message.is-shown')
    expect(page.evaluate_script("getComputedStyle(document.getElementById('feedback-message')).animationName")).to eq 'none'
  end

  # ヘッドレス Chrome は幅 500px より狭くならないので、幅 390px の iframe の中で確かめる
  it 'スマホ幅（390px）でも、知らせがキーボードの横幅からはみ出さない' do
    page.execute_script(<<~JS)
      document.body.innerHTML = '<iframe id="phone" src="/" style="width: 390px; height: 844px;"></iframe>';
    JS
    within_frame('phone') do
      find('#typing-input', wait: 10)
      type_word('ringo')
      type_word('gorira')
      type_word('ringo')
      expect(page).to have_css('#feedback-message.is-shown')
      message = rect('#feedback-message')
      keyboard = rect('#keyboard-layout')
      expect(message['left']).to be >= keyboard['left']
      expect(message['right']).to be <= keyboard['right']
    end
  end
end
