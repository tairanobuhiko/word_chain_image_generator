require 'rails_helper'

RSpec.describe 'キーを押したときの指のガイド', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon').click
    watch_guide
  end

  # 「動きを減らす」設定はブラウザに残り、続けて流れるほかのテストにも効いてしまうので、毎回元に戻す
  after do
    page.driver.browser.execute_cdp('Emulation.setEmulatedMedia', features: [])
  end

  # 指が光るのは短い間だけなので、光った瞬間の指・色・動きを、ブラウザの中で記録しておく
  def watch_guide
    page.execute_script(<<~JS)
      window.guideLog = [];
      new MutationObserver(() => {
        const pressed = [...document.querySelectorAll('#finger-guide .is-pressed')];
        const key = document.querySelector('#keyboard-layout .is-guided');
        if (pressed.length === 0) return;
        window.guideLog.push({
          fingers: [...new Set(pressed.map((finger) => finger.dataset.finger))],
          fingerColor: getComputedStyle(pressed[0]).fill,
          keyColor: key && getComputedStyle(key).backgroundColor,
          transform: getComputedStyle(pressed[0]).transform,
          transition: getComputedStyle(pressed[0]).transitionDuration
        });
      }).observe(document.getElementById('typing-game'), { attributes: true, subtree: true, attributeFilter: ['class'] });
    JS
  end

  def guide_log
    page.evaluate_script('window.guideLog')
  end

  def pressed_fingers
    guide_log.last['fingers']
  end

  it '画面のキーボードで K を押すと、右手の中指が光り「K は右手の中指で押す」と出る' do
    find('.key[data-key="k"]').click
    expect(page).to have_css('#finger-guide-caption', text: 'K は右手の中指で押す')
    expect(pressed_fingers).to eq ['right-middle']
  end

  it '押したキーと指が、同じ色で光る' do
    find('.key[data-key="k"]').click
    expect(page).to have_css('#finger-guide-caption', text: 'K は')
    expect(guide_log.last['fingerColor']).to eq guide_log.last['keyColor']
  end

  it '手元のキーボードで F を打つと、左手の人差し指が光る' do
    find('#typing-input').send_keys('f')
    expect(page).to have_css('#finger-guide-caption', text: 'F は左手の人差し指で押す')
    expect(pressed_fingers).to eq ['left-index']
  end

  it '手元のキーボードで space を打つと、親指が光る' do
    find('#typing-input').send_keys(:space)
    expect(page).to have_css('#finger-guide-caption', text: 'space は親指で押す')
    expect(pressed_fingers).to eq ['thumb']
  end

  it '画面のキーボードで右の shift を押すと、右手の小指が光る' do
    all('.key[data-key="shift"]').last.click
    expect(page).to have_css('#finger-guide-caption', text: 'shift は右手の小指で押す')
    expect(pressed_fingers).to eq ['right-pinky']
  end

  it '続けて速く打っても、光る指はいつも 1 本だけで、入力も遅れない' do
    find('#typing-input').send_keys('kakikukeko')
    expect(page).to have_field('typing-input', with: 'かきくけこ')
    expect(page).to have_css('#finger-guide-caption', text: 'O は右手の薬指で押す')
    expect(pressed_fingers).to eq ['right-ring']
    expect(guide_log.map { |log| log['fingers'].size }).to all(eq 1)
  end

  it 'しばらく打たないと、指の光が消える' do
    find('.key[data-key="k"]').click
    expect(page).to have_css('#finger-guide-caption', text: 'K は')
    expect(page).to have_no_css('#finger-guide .is-pressed', visible: :all, wait: 3)
    expect(page).to have_no_css('#keyboard-layout .is-guided', wait: 3)
  end

  it '動きを減らす設定の人には、指を動かさず色だけ変える' do
    page.driver.browser.execute_cdp('Emulation.setEmulatedMedia',
                                    features: [{ name: 'prefers-reduced-motion', value: 'reduce' }])
    find('.key[data-key="k"]').click
    expect(page).to have_css('#finger-guide-caption', text: 'K は')
    expect(guide_log.last['fingerColor']).to eq guide_log.last['keyColor']
    expect(guide_log.last['transform']).to eq 'none'
    expect(guide_log.last['transition']).to eq '0s'
  end

  it '補助の文字は左手と右手の間に出て、文字の長さが変わっても手の位置は動かない' do
    hand_positions = lambda do
      page.evaluate_script(<<~JS)
        ['.finger-guide-hand--left', '#finger-guide-caption', '.finger-guide-hand--right']
          .map((selector) => document.querySelector(selector).getBoundingClientRect())
          .map((rect) => [Math.round(rect.left), Math.round(rect.right)])
      JS
    end
    find('.key[data-key="k"]').click
    left, caption, right = hand_positions.call
    expect(left[1]).to be <= caption[0]
    expect(caption[1]).to be <= right[0]

    find('.key[data-key="backspace"]').click
    expect(page).to have_css('#finger-guide-caption', text: 'delete は右手の小指で押す')
    expect([hand_positions.call.first, hand_positions.call.last]).to eq [left, right]
  end

  # 指の付け根は手のひらの下に隠れているので、見えている長さは指先の高さで比べる（y が小さいほど高い）
  it '指先は、中指がいちばん高く、小指がいちばん低い' do
    tips = page.evaluate_script(<<~JS)
      Object.fromEntries(['left-pinky', 'left-ring', 'left-middle', 'left-index'].map((name) =>
        [name, document.querySelector(`#finger-guide [data-finger="${name}"] path`).getBBox().y]))
    JS
    expect(tips['left-middle']).to be < [tips['left-ring'], tips['left-index']].min
    expect([tips['left-ring'], tips['left-index']].max).to be < tips['left-pinky']
  end

  it '補助の文字には白い下地があり、まだ何も押していないときは下地も出ない' do
    expect(page).to have_css('#finger-guide-caption', visible: :hidden)
    find('.key[data-key="k"]').click
    expect(page).to have_css('#finger-guide-caption', visible: :visible, text: 'K は')
    background = page.evaluate_script("getComputedStyle(document.getElementById('finger-guide-caption')).backgroundColor")
    expect(background).not_to eq 'rgba(0, 0, 0, 0)'
  end

  it 'PC 幅では手の絵が出て、スマホ・タブレット幅（768px 以下）では出ない' do
    expect(page).to have_css('#finger-guide', visible: :visible)
    page.current_window.resize_to(700, 900)
    expect(page).to have_css('#finger-guide', visible: :hidden)
  end
end
