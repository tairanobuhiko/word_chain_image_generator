require 'rails_helper'

RSpec.describe 'プライバシーポリシー', type: :request do
  it 'IP アドレスをハッシュにして、画像生成の回数の上限に使うことが書いてある' do
    get games_privacy_policy_path
    expect(response.body).to include('IP アドレス')
    expect(response.body).to include('元に戻せない形')
    expect(response.body).to include('回数の上限')
  end
end
