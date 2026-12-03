require 'rails_helper'

RSpec.describe '.github/workflows/rails.ci.yml' do
  # YAML 1.1 では on が true として読まれるため、キーは true になる
  let(:triggers) { YAML.load_file(Rails.root.join('.github/workflows/rails.ci.yml'))[true] }

  it 'main へのプッシュで CI が流れる' do
    expect(triggers.dig('push', 'branches')).to eq(['main'])
  end

  it 'main 向けの PR で CI が流れる' do
    expect(triggers.dig('pull_request', 'branches')).to eq(['main'])
  end
end
