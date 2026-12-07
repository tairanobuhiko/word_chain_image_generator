require 'rails_helper'

# ふつうのゲーム画面は、かな入力モード（IME）やスマホの OS のキーボードを働かせず、ローマ字で打つ（#95）
# 隠しモード /kana だけは、IME で単語を打てる。どちらの画面でも、足せる単語はひらがな・カタカナ・「ー」だけ
RSpec.describe 'かな入力モードと隠しモード /kana', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
  end

  def open_game(path = root_path)
    visit path
    first('#close-how-to-play-icon', minimum: 0, wait: 10)&.click
    expect(page).to have_css('#typing-input')
  end

  def chain_words
    all('#word-chain-status-container .word-item', minimum: 0).map { |node| node.text.lines.first.strip }
  end

  describe 'ふつうのゲーム画面' do
    before { open_game }

    it '入力欄は書き込めない欄で、スマホの OS のキーボードも出さない（readonly と inputmode="none"）' do
      expect(page).to have_css('#typing-input[readonly][inputmode="none"]')
    end

    it '手元のキーボードのローマ字で打つと、今までどおりひらがなになり、Backspace で消せる' do
      find('#typing-input').send_keys('ringo')
      expect(find('#typing-input').value).to eq 'りんご'
      find('#typing-input').send_keys(:backspace)
      expect(find('#typing-input').value).to eq 'りん'
    end

    it '漢字の入った単語は足さずに、ひらがなかカタカナで打つよう知らせる' do
      put_word('日本語')
      find('#typing-input').send_keys(:enter)
      expect(page).to have_css('#feedback-message.is-shown[data-kind="rule"]', text: 'ひらがなか カタカナで うってね')
      expect(chain_words).to be_empty
    end

    it '英字や数字の入った単語も足さない' do
      %w[abc りんご1].each do |word|
        put_word(word)
        find('#typing-input').send_keys(:enter)
        expect(page).to have_css('#feedback-message.is-shown', text: 'ひらがなか カタカナで うってね')
      end
      expect(chain_words).to be_empty
    end

    it 'カタカナと「ー」の単語は足せる' do
      put_word('ラッパー')
      find('#typing-input').send_keys(:enter)
      expect(chain_words).to eq ['ラッパー']
    end

    it '画面に /kana へのリンクはない' do
      expect(page).to have_no_css('a[href="/kana"]', visible: :all)
    end

    it '「あそびかた」は、かな入力モードのままでもローマ字で打てることを伝える' do
      find('#show-how-to-play').click
      expect(page).to have_css('#how-to-play-content', text: 'かな入力モードのままでも、ローマ字で打てます。')
      expect(page).to have_no_css('#how-to-play-content', text: 'サポート外')
    end
  end

  describe '隠しモード /kana' do
    before { open_game('/kana') }

    it '入力欄は書き込める欄で、入力欄の上に、かな入力モードであることを 1 行で知らせる' do
      expect(page).to have_no_css('#typing-input[readonly]')
      expect(page).to have_css('.kana-mode-note', text: 'かな入力モード（タイム・ナビは動きません）')
    end

    it 'かなで打った単語を、Enter で足せる' do
      fill_in 'typing-input', with: 'りんご'
      find('#typing-input').send_keys(:enter)
      expect(chain_words).to eq ['りんご']
    end

    it '漢字に変換した単語は足さずに知らせる' do
      fill_in 'typing-input', with: '林檎'
      find('#typing-input').send_keys(:enter)
      expect(page).to have_css('#feedback-message.is-shown', text: 'ひらがなか カタカナで うってね')
      expect(chain_words).to be_empty
    end
  end
end
