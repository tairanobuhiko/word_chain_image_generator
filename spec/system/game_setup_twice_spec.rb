require 'rails_helper'

# 画面を移る途中などで、同じゲーム画面に準備の合図（turbo:load）がもう一度来ても、二重に準備しない（#83）
RSpec.describe 'ゲーム画面の準備が二度動いたとき', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    page.current_window.resize_to(1200, 900)
    visit root_path
    find('#close-how-to-play-icon', wait: 10).click
  end

  def fire_turbo_load
    page.execute_script("document.dispatchEvent(new Event('turbo:load'))")
  end

  def badge_texts
    page.evaluate_script("[...document.querySelectorAll('#word-count, #typing-time')].map((e) => e.textContent)")
  end

  it '同じ画面にもう一度準備の合図が来ても、単語数とタイムのバッジは 1 つずつで、空のバッジ（小さな円）が出ない' do
    fire_turbo_load
    expect(badge_texts).to eq ['現在の単語数: 0', 'タイム: 0秒']
  end

  it '同じ画面にもう一度準備の合図が来ても、画面のキーボードで 1 回押すと 1 文字だけ入る' do
    fire_turbo_load
    find('.key[data-key="a"]').click
    expect(page).to have_field('typing-input', with: 'あ')
  end

  it '保存しておいた写し（Turbo のキャッシュ）から見せた画面でも、バッジは 1 つずつで、キーボードも動く' do
    page.execute_script(<<~JS)
      document.body.replaceWith(document.body.cloneNode(true));
      document.dispatchEvent(new Event('turbo:load'));
    JS
    expect(badge_texts).to eq ['現在の単語数: 0', 'タイム: 0秒']
    find('.key[data-key="a"]').click
    expect(page).to have_field('typing-input', with: 'あ')
  end
end
