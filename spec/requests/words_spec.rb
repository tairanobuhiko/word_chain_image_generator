require 'rails_helper'

# 単語を足すたびに、辞書にあることばかをサーバーに聞く（#113）
RSpec.describe 'ことばの確かめ', type: :request do
  # リクエストとシステムのテストでは、ふだんは辞書を「いつもある」に差しかえている（spec/support/external_services.rb）
  before { allow(WordDictionary).to receive(:include?).and_call_original }

  it '辞書にあることばは exists: true を返す' do
    get words_check_path, params: { word: 'りんご' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('exists' => true)
  end

  it '辞書にないことばは exists: false を返す' do
    get words_check_path, params: { word: 'りんごぱ' }
    expect(response.parsed_body).to eq('exists' => false)
  end

  it 'ことばがないときや、かな以外のときは exists: false を返す' do
    get words_check_path
    expect(response.parsed_body).to eq('exists' => false)
    get words_check_path, params: { word: '林檎' }
    expect(response.parsed_body).to eq('exists' => false)
  end
end
