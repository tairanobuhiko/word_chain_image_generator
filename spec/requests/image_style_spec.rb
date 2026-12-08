require 'rails_helper'
require 'webmock/rspec'

# 画像生成のたびに画風を 1 つ選び、プロンプトに足して、記録に残す（#111）
RSpec.describe '画像生成の画風', type: :request do
  let(:endpoint) { ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT') }
  let(:dummy_b64) { Base64.strict_encode64(File.read('public/images/test_image.jpg')) }

  before do
    sign_in FactoryBot.create(:user)
    stub_request(:post, endpoint).to_return(status: 200, body: { data: [{ b64_json: dummy_b64 }] }.to_json,
                                            headers: { 'Content-Type' => 'application/json' })
  end

  def sent_prompt
    prompt = nil
    expect(a_request(:post, endpoint).with { |request| prompt = JSON.parse(request.body)['prompt'] }).to have_been_made
    prompt
  end

  it '選んだ画風の文を、訳した単語の後ろに足して Azure に送る' do
    post games_create_path, params: { words: %w[りす すいか かえる るびー びーる], style: 'manga' }
    expect(response).to have_http_status(:ok)
    expect(sent_prompt).to eq "squirrel. #{ImageStyle.find('manga').prompt}"
  end

  it '選んだ画風を記録に残し、子どもに見せる名前を返す（記録の prompt は今までどおり訳した単語）' do
    post games_create_path, params: { words: %w[りす すいか かえる るびー びーる], style: 'nendo' }
    record = ImageGenerate.last
    expect(record.image_style).to eq 'nendo'
    expect(record.prompt).to eq 'squirrel'
    expect(response.parsed_body['image_style']).to eq 'ねんどの人形'
  end

  it '「おまかせ」のときは一覧からランダムに選び、選ばれた画風を記録に残す' do
    allow(ImageStyle).to receive(:random).and_return(ImageStyle.find('pastel'))
    post games_create_path, params: { words: %w[りす すいか かえる るびー びーる], style: 'random' }
    expect(ImageGenerate.last.image_style).to eq 'pastel'
    expect(sent_prompt).to end_with ImageStyle.find('pastel').prompt
  end

  it '画風を送らないときも、ランダムに選ぶ' do
    post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
    expect(ImageStyle::ALL.map(&:key)).to include(ImageGenerate.last.image_style)
  end
end
