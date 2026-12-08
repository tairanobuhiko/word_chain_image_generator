require 'rails_helper'
require 'webmock/rspec'

# テストでは外部サービスを本当に呼ばない（#79）
RSpec.describe '外部サービスの差しかえ', type: :request do
  it 'localhost 以外への通信は止まり、差しかえ漏れがあればテストが落ちる' do
    expect { Net::HTTP.get(URI('https://script.google.com/')) }.to raise_error(WebMock::NetConnectNotAllowedError)
  end

  it '翻訳・不適切語チェック・短縮 URL は、テストの中で差しかえなくても、いつも差しかえられている' do
    sign_in FactoryBot.create(:user)
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                 headers: { 'Content-Type' => 'application/json' })

    post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }

    expect(response.status).to eq 200
    record = ImageGenerate.last
    expect(record.prompt).to eq 'squirrel'
    expect(response.parsed_body['image_url']).to eq "https://word-chain-image-generator.onrender.com/images/#{record.id}"
  end
end
