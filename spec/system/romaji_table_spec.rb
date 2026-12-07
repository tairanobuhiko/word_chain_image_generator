require 'rails_helper'

# ローマ字表を大文字にし、行を子音、列を母音（A・I・U・E・O）でそろえる（#87）
RSpec.describe 'ローマ字表', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
    find('#show-romaji-map').click
    wait_for_romaji_map
  end

  # ローマ字表は、ふくらみながら出る（popUp）。ふくらみ終わってから確かめる
  def wait_for_romaji_map
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.05 until page.evaluate_script(<<~JS)
        (() => {
          const content = document.getElementById('romaji-map-content');
          const transform = getComputedStyle(content).transform;
          return content.offsetParent !== null && (transform === 'none' || transform === 'matrix(1, 0, 0, 1, 0, 0)');
        })()
      JS
    end
  end

  # 行の見出し（K など）から、その行の A・I・U・E・O のマスを [ひらがな, ローマ字] で返す
  def row_cells(label)
    page.evaluate_script(<<~JS)
      (() => {
        const row = [...document.querySelectorAll('#romaji-to-hiragana-table tbody tr')]
          .find((tr) => tr.querySelector('th')?.textContent.trim() === '#{label}');
        if (!row) return null;
        return [...row.querySelectorAll('td')].map((td) => [
          td.querySelector('.romaji-kana')?.textContent || '',
          td.querySelector('.romaji-keys')?.textContent || ''
        ]);
      })()
    JS
  end

  it '清音・濁音と半濁音・拗音・そのほか の見出しで分かれている' do
    sections = all('#romaji-to-hiragana-table .romaji-section').map(&:text)
    expect(sections).to eq ['清音', '濁音・半濁音', '拗音', 'そのほか']
  end

  it '列の見出しは、大文字の A・I・U・E・O' do
    heads = all('#romaji-to-hiragana-table thead th').map(&:text).reject(&:empty?)
    expect(heads).to eq %w[A I U E O]
  end

  it 'K の行には、か・き・く・け・こ が、それぞれの母音の列に並ぶ' do
    expect(row_cells('K')).to eq [%w[か KA], %w[き KI], %w[く KU], %w[け KE], %w[こ KO]]
  end

  it '同じひらがなになる書き方は、同じマスにまとめる（し は SI / SHI）' do
    expect(row_cells('S')[1]).to eq ['し', 'SI / SHI']
    expect(row_cells('T')[1]).to eq ['ち', 'TI / CHI']
    expect(row_cells('T')[2]).to eq ['つ', 'TU / TSU']
  end

  it 'ない組み合わせのマスは、詰めずに空けておく（Y の行の I と E）' do
    expect(row_cells('Y')).to eq [%w[や YA], ['', ''], %w[ゆ YU], ['', ''], %w[よ YO]]
  end

  it '拗音の行も、同じ列にそろう' do
    expect(row_cells('KY')).to eq [%w[きゃ KYA], ['', ''], %w[きゅ KYU], ['', ''], %w[きょ KYO]]
    expect(row_cells('HY')).to eq [%w[ひゃ HYA], ['', ''], %w[ひゅ HYU], %w[ひぇ HYE], %w[ひょ HYO]]
  end

  it 'どのマスのローマ字も大文字で、その列の母音で終わる（行や列がずれていない）' do
    mismatches = page.evaluate_script(<<~JS)
      (() => {
        const vowels = ['A', 'I', 'U', 'E', 'O'];
        const bad = [];
        document.querySelectorAll('#romaji-to-hiragana-table tbody tr:not(.romaji-row-special)').forEach((tr) => {
          tr.querySelectorAll('td').forEach((td, index) => {
            const keys = td.querySelector('.romaji-keys')?.textContent || '';
            if (!keys) return;
            keys.split(' / ').forEach((key) => {
              if (key !== key.toUpperCase() || !key.endsWith(vowels[index])) bad.push(key);
            });
          });
        });
        return bad;
      })()
    JS
    expect(mismatches).to be_empty
  end

  it '「ん」と「ー」は、5 つの列をまとめた 1 マスで出る' do
    expect(row_cells('ん')).to eq [['ん', 'NN / N']]
    expect(row_cells('ー')).to eq [%w[ー -]]
  end

  it '「っ」の行は表に出さず、同じ子音を 2 回打つと「っ」になることを 1 行で伝える' do
    expect(page).to have_no_css('#romaji-to-hiragana-table', text: 'っ')
    expect(page).to have_css('#romaji-map-content .romaji-note', text: '同じ子音を 2 回打つと「っ」になるよ')
    expect(page).to have_css('#romaji-map-content .romaji-note', text: 'KKA → っか')
  end

  # ヘッドレス Chrome は幅 500px より狭くならないので、幅 390px の iframe の中で開いて測る
  it 'スマホ幅（390px）でも、表がローマ字表の枠からはみ出さない' do
    page.execute_script(<<~JS)
      document.body.innerHTML = '<iframe id="phone" src="/" style="width: 390px; height: 844px;"></iframe>';
    JS
    within_frame('phone') do
      find('#show-romaji-map', wait: 10).click
      wait_for_romaji_map
      overflow = page.evaluate_script(<<~JS)
        document.getElementById('romaji-to-hiragana-table').getBoundingClientRect().right -
          document.getElementById('romaji-map-content').getBoundingClientRect().right
      JS
      expect(overflow).to be <= 0
    end
  end
end
