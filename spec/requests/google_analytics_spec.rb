require 'rails_helper'

# Google アナリティクスのタグは本番だけで読み込む（#78）
# テストや開発で読み込むと、画面の読み込みが遅れ、本番の閲覧の数字にも入ってしまうため
RSpec.describe 'Google アナリティクスのタグ', type: :request do
  it 'テストの環境では読み込まない' do
    get games_index_path
    expect(response.body).not_to include('googletagmanager.com')
    expect(response.body).not_to include("gtag('config'")
  end

  it '本番の環境では読み込む' do
    allow(Rails.env).to receive(:production?).and_return(true)
    get games_index_path
    expect(response.body).to include('https://www.googletagmanager.com/gtag/js?id=G-97DL6TGER8')
    expect(response.body).to include("gtag('config', 'G-97DL6TGER8')")
  end
end
