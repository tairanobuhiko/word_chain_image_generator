require 'rails_helper'
require 'webmock/rspec'

RSpec.describe WordFilterService do
  let(:words) { %w[りす すいか] }

  it 'チェックが成功すると、不適切語を除いた単語を返す' do
    stub_request(:get, /script\.google\.com/)
      .to_return(status: 200, body: { filteredWords: ['りす'] }.to_json)
    expect(described_class.filter_words(words)).to eq(['りす'])
  end

  it 'チェック役のサービスがエラーを返すと nil を返す' do
    stub_request(:get, /script\.google\.com/).to_return(status: 500, body: '')
    expect(described_class.filter_words(words)).to be_nil
  end

  it 'チェック役のサービスにつながらないと nil を返す' do
    stub_request(:get, /script\.google\.com/).to_raise(SocketError)
    expect(described_class.filter_words(words)).to be_nil
  end

  it '応答に filteredWords がないと nil を返す' do
    stub_request(:get, /script\.google\.com/).to_return(status: 200, body: {}.to_json)
    expect(described_class.filter_words(words)).to be_nil
  end
end
