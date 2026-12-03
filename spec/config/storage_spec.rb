require 'rails_helper'
require 'webmock/rspec'

RSpec.describe 'config/storage.yml の supabase' do
  let(:endpoint) { 'https://project-ref.supabase.co/storage/v1/s3' }
  let(:service) do
    configs = ActiveSupport::ConfigurationFile.parse(Rails.root.join('config/storage.yml'))
    ActiveStorage::Service.configure(:supabase, configs.deep_symbolize_keys)
  end

  around do |example|
    env = {
      'SUPABASE_S3_ENDPOINT' => endpoint,
      'SUPABASE_S3_REGION' => 'ap-northeast-1',
      'SUPABASE_S3_ACCESS_KEY_ID' => 'dummy-access-key',
      'SUPABASE_S3_SECRET_ACCESS_KEY' => 'dummy-secret-key'
    }
    original = env.keys.index_with { |key| ENV[key] }
    env.each { |key, value| ENV[key] = value }
    # rails_helper の net_http_connect_on_start: true のままだと、AWS SDK がスタブとの照合前に本物の接続を始めるため止める
    WebMock.disable_net_connect!
    example.run
  ensure
    WebMock.allow_net_connect!(net_http_connect_on_start: true)
    original.each { |key, value| ENV[key] = value }
  end

  it 'Supabase の S3 の接続口に、バケット名をパスに含めて保存する' do
    stub_request(:put, "#{endpoint}/word-chain-image-generator/sample-key")

    service.upload('sample-key', StringIO.new('dummy image'))

    expect(WebMock).to have_requested(:put, "#{endpoint}/word-chain-image-generator/sample-key")
  end
end
