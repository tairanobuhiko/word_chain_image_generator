require 'rails_helper'

RSpec.describe 'ギャラリーのカードの並び', type: :system do
  before do
    driven_by(:selenium_chrome_headless)
    # 作者名の長さが違うカードを並べる。'あ' は 1 文字、'abcdef' は 6 文字（登録できる上限）
    %w[あ abcdef].each do |name|
      FactoryBot.create(:image_generate, user: FactoryBot.create(:user, name:))
    end
    # 上限ができる前に登録された、7 文字以上の名前のユーザーもいる
    long_name_user = FactoryBot.create(:user)
    long_name_user.update_column(:name, 'Nobuchan')
    FactoryBot.create(:image_generate, user: long_name_user)
    FactoryBot.create(:image_generate, user: FactoryBot.create(:user, name: 'てすと'))
  end

  # しりとりの帯と作者名の、画面の上からの位置をカードごとに取る
  def tops_of(selector)
    page.evaluate_script(
      "Array.from(document.querySelectorAll('#{selector}')).map(e => Math.round(e.getBoundingClientRect().top))"
    )
  end

  # PC（4 列）、lg（3 列）、sm（2 列）の幅で確かめる
  [[1900, 1000], [1100, 1000], [700, 1000]].each do |width, height|
    it "幅 #{width}px で、同じ行のカードのしりとりの帯の高さがそろう" do
      page.current_window.resize_to(width, height)
      visit images_gallery_path
      columns = page.evaluate_script(
        "getComputedStyle(document.querySelector('.gallery-grid')).gridTemplateColumns.split(' ').length"
      )
      tops_of('.gallery-word-chain').each_slice(columns) do |row|
        expect(row.uniq.size).to eq(1), "同じ行の帯の位置がずれている: #{row}"
      end
    end
  end

  it '作者名は 1 行に収まり、ユーザーページへのリンクのまま' do
    page.current_window.resize_to(1900, 1000)
    visit images_gallery_path
    heights = page.evaluate_script(
      "Array.from(document.querySelectorAll('.gallery-author')).map(e => e.getBoundingClientRect().height)"
    )
    expect(heights.uniq.size).to eq(1)
    expect(page).to have_link(href: %r{/users/\d+}, count: 4)
  end
end
