require 'rails_helper'

# スマホで画面のキーボードを連打しても、画面がズームしない（#115）
# touch-action: manipulation で、ピンチズームとスクロールは残したまま、ダブルタップズームだけを止める
# ズームしないことそのものは、テストのブラウザでは確かめられないので、指定が付いていることを確かめる（実機で確かめる）
RSpec.describe 'スマホのダブルタップズーム', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
  end

  def computed(selector, property)
    page.evaluate_script("getComputedStyle(document.querySelector('#{selector}')).#{property}")
  end

  it 'ゲーム画面のページ全体で、ダブルタップズームを止める（touch-action: manipulation）' do
    visit root_path
    # touch-action は子に引き継がれないが、ブラウザは親から子までの指定を重ねて使うので、html に付ければキーの上のダブルタップズームも止まる
    expect(computed('html', 'touchAction')).to eq 'manipulation'
  end

  it 'ほかの画面（ギャラリー）でも、ダブルタップズームを止める' do
    visit images_gallery_path
    expect(computed('html', 'touchAction')).to eq 'manipulation'
  end

  it '指 2 本で広げるズームは止めない（viewport に user-scalable=no や maximum-scale を付けない）' do
    visit root_path
    viewport = find('meta[name="viewport"]', visible: false)[:content]
    expect(viewport).not_to match(/user-scalable\s*=\s*(no|0)/)
    expect(viewport).not_to include('maximum-scale')
  end

  it '画面のキーボードのキーの文字は、連打や長押しで選ばれない（user-select: none）' do
    visit root_path
    expect(computed('#keyboard-container', 'userSelect')).to eq 'none'
    expect(computed('.key[data-key="space"]', 'userSelect')).to eq 'none'
  end

  it '画面のキーボードのキーを押すと、今までどおり文字が入る' do
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    find('.key[data-key="k"]').click
    find('.key[data-key="a"]').click
    expect(find('#typing-input').value).to eq 'か'
  end
end
