require 'rails_helper'

# メニューの項目の文字の始まりをそろえ、ギャラリーへのリンクを「みんなの作品展」にする（#132）
# 以前は「ギャラリー（みんなの作品例）」が 2 行に折り返し、メニューの外側の真ん中寄せを引き継いで、各行が真ん中に寄っていた
RSpec.describe 'メニューの文字のそろえと「みんなの作品展」', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    open_menu
  end

  # リンクの文字の、行ごとの左端の位置を返す
  def line_lefts(text)
    page.evaluate_script(<<~JS)
      (() => {
        const link = Array.from(document.querySelectorAll('.global-navigation__link'))
          .find(el => el.textContent.trim() === '#{text}');
        const range = document.createRange();
        range.selectNodeContents(link);
        return Array.from(range.getClientRects()).map(rect => Math.round(rect.left));
      })()
    JS
  end

  it 'メニューの見出しとリンクは、2 行に折り返しても左にそろう' do
    aligns = page.evaluate_script(
      "Array.from(document.querySelectorAll('.global-navigation__link')).map(el => getComputedStyle(el).textAlign)"
    )
    expect(aligns.uniq).to eq ['left']
  end

  it '「みんなの作品展」は 1 行に収まり、文字の始まりが「ログイン」と同じ' do
    lefts = line_lefts('みんなの作品展')
    expect(lefts.size).to eq 1
    expect(lefts.first).to eq line_lefts('ログイン').first
  end

  it '「みんなの作品展」を押すと、見出しが「みんなの作品展」のギャラリー画面が開く' do
    within('#js-global-navigation') { click_link 'みんなの作品展' }
    expect(page).to have_current_path(images_gallery_path)
    expect(page).to have_css('h2', text: 'みんなの作品展')
  end

  it 'ギャラリー画面の見出しは、しりとりフィールドと同じ斜めのピンクの帯' do
    visit images_gallery_path
    style = page.evaluate_script(<<~JS)
      (() => {
        const s = getComputedStyle(document.querySelector('h2.gallery-title'));
        return { background: s.backgroundColor, color: s.color, transform: s.transform, font: s.fontFamily };
      })()
    JS
    expect(style['background']).to eq 'rgb(240, 158, 215)' # しりとりフィールドの帯と同じ #f09ed7
    expect(style['color']).to eq 'rgb(255, 255, 255)'
    expect(style['transform']).not_to eq 'none' # 斜め
    expect(style['font']).to include 'Mochiy Pop One'
  end
end
