require 'rails_helper'
require 'webmock/rspec'

RSpec.describe GptImageService do
  let(:endpoint) { ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT') }

  context 'API が画像データを返した場合' do
    it '画像のバイト列とステータスコード200を返す' do
      stub_request(:post, endpoint)
        .to_return(
          status: 200,
          body: { created: Time.now.to_i, data: [{ b64_json: Base64.strict_encode64('dummy image') }] }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

      expect(GptImageService.query('Squirrel')).to eq(['dummy image', 200, nil])
    end
  end

  context 'API が200を返したが画像データが無い場合' do
    it 'data が無いJSONならステータスコード500を返し、応答の中身をログに出す' do
      body = { created: Time.now.to_i, error: { code: 'content_filter' } }.to_json
      stub_request(:post, endpoint)
        .to_return(status: 200, body:, headers: { 'Content-Type' => 'application/json' })
      allow(Rails.logger).to receive(:error)

      expect(GptImageService.query('Squirrel')).to eq(['', 500, nil])
      expect(Rails.logger).to have_received(:error).with(/想定外のレスポンス: .*content_filter/)
    end

    it 'JSON以外の応答ならステータスコード500を返す' do
      stub_request(:post, endpoint)
        .to_return(status: 200, body: '<html>maintenance</html>', headers: { 'Content-Type' => 'text/html' })

      expect(GptImageService.query('Squirrel')).to eq(['', 500, nil])
    end
  end

  context 'API がレート制限を返した場合' do
    it 'ステータスコード429を返す' do
      stub_request(:post, endpoint).to_return(status: 429, body: '')

      expect(GptImageService.query('Squirrel')).to eq(['', 429, nil])
    end
  end

  context 'API が安全チェックで止めた場合' do
    it 'ステータスコード400と、エラーの種類 moderation_blocked を返す' do
      body = { error: { code: 'moderation_blocked', moderation_details: { moderation_stage: 'output' } } }.to_json
      stub_request(:post, endpoint)
        .to_return(status: 400, body:, headers: { 'Content-Type' => 'application/json' })

      expect(GptImageService.query('Squirrel')).to eq(['', 400, 'moderation_blocked'])
    end

    it 'JSON以外の応答ならエラーの種類は nil を返す' do
      stub_request(:post, endpoint).to_return(status: 400, body: 'Bad Request')

      expect(GptImageService.query('Squirrel')).to eq(['', 400, nil])
    end
  end
end
