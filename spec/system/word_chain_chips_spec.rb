require 'rails_helper'

# 単語の並びを、丸いチップと矢印で見せる（#90）。ギャラリー・詳細ページ・マイページで同じ部品（shared/_word_chain）を使う
# 詳細ページは、画像・作者・日付・単語の並びがスクロールせずに 1 画面に収まる（PC 幅では横に並べる）
RSpec.describe '単語の並びのチップ', type: :system do
  let(:words) { %w[リス スイカ カエル ルビー ビール] }
  let!(:image) { FactoryBot.create(:image_generate) } # 単語の並びは「リス, スイカ, カエル, ルビー, ビール」

  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1280, 800)
  end

  # システムテストでは、画面写真の部品（ScreenshotHelper）の image_path が、詳細ページのアドレスを作る image_path を隠すので、名前で呼ぶ
  def image_page(record)
    Rails.application.routes.url_helpers.image_path(record)
  end

  def chip_texts(scope = page)
    scope.all('.word-chain__chip').map(&:text)
  end

  def rect(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const r = document.querySelector('#{selector}').getBoundingClientRect();
        return { top: r.top, bottom: r.bottom, left: r.left, right: r.right };
      })()
    JS
  end

  def viewport_height
    page.evaluate_script('window.innerHeight')
  end

  shared_examples '単語の並びの部品' do
    it '単語を、順番どおりにチップで並べる' do
      expect(chip_texts(find('.word-chain', match: :first))).to eq words
    end

    it '読み上げソフトには、番号つきの一覧として単語だけを伝え、矢印は飾りとして読まない' do
      list = find('ol.word-chain[aria-label="しりとりのことば"]', match: :first)
      expect(list).to have_css('li', count: words.size)
      expect(list).to have_css('.word-chain__arrow[aria-hidden="true"]', count: words.size - 1)
    end
  end

  describe 'ギャラリー' do
    before { visit images_gallery_path }

    it_behaves_like '単語の並びの部品'

    # 横にスクロールする帯にだけスクロールバーが出て、短い帯より高くなっていた（変える前の画面写真で分かった）
    it '単語が多くても 1 行のまま横にスクロールでき、短い並びのカードとも帯の高さがそろう' do
      FactoryBot.create(:image_generate, word_chain: Array.new(15) { |i| "ながいことば#{i}" }.join(','))
      FactoryBot.create(:image_generate, word_chain: 'ゴリラ,ラッパ')
      visit images_gallery_path
      sizes = page.evaluate_script(<<~JS)
        Array.from(document.querySelectorAll('.gallery-word-chain'))
          .map((band) => ({ height: Math.round(band.getBoundingClientRect().height), scroll: band.scrollWidth > band.clientWidth }))
      JS
      expect(sizes.map { |size| size['height'] }.uniq.size).to eq 1
      expect(sizes.map { |size| size['scroll'] }).to include(true)
    end
  end

  describe '詳細ページ' do
    it_behaves_like '単語の並びの部品' do
      before { visit image_page(image) }
    end

    it 'PC 幅では、画像の右に単語の並びがあり、スクロールせずに 1 画面に収まる' do
      visit image_page(image)
      picture = rect('.image-detail__picture')
      chain = rect('.word-chain')
      expect(chain['left']).to be >= picture['right']
      expect(picture['bottom']).to be <= viewport_height
      expect(chain['bottom']).to be <= viewport_height
      expect(page).to have_link("作者：#{image.user.name}")
    end

    it '単語が多いときは折り返し、横にはみ出さない' do
      long = FactoryBot.create(:image_generate, word_chain: Array.new(20) { |i| "ことば#{i}" }.join(','))
      visit image_page(long)
      overflow = page.evaluate_script(<<~JS)
        (() => { const list = document.querySelector('.word-chain'); return list.scrollWidth - list.clientWidth; })()
      JS
      expect(overflow).to be <= 0
      tops = page.evaluate_script(<<~JS)
        Array.from(document.querySelectorAll('.word-chain__chip')).map((chip) => Math.round(chip.getBoundingClientRect().top))
      JS
      expect(tops.uniq.size).to be > 1
    end

    # ヘッドレス Chrome は幅 500px より狭くならないので、幅 390px の iframe の中で開いて確かめる
    it 'スマホ幅（390px）では縦に並び、画像・作者・日付・単語の並びがスクロールせずに 1 画面に収まる' do
      visit images_gallery_path
      page.execute_script(<<~JS, image_page(image))
        document.body.innerHTML = `<iframe id="phone" src="${arguments[0]}" style="width: 390px; height: 844px;"></iframe>`;
      JS
      within_frame('phone') do
        expect(page).to have_css('.word-chain__chip', count: words.size, wait: 10)
        picture = rect('.image-detail__picture')
        chain = rect('.word-chain')
        expect(chain['top']).to be >= picture['bottom']
        expect(chain['bottom']).to be <= viewport_height
        expect(page).to have_link("作者：#{image.user.name}")
      end
    end
  end

  describe 'マイページ' do
    before { visit user_path(image.user) }

    it_behaves_like '単語の並びの部品'
  end
end
