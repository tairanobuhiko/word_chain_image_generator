require 'rails_helper'

RSpec.describe 'Users', type: :request do
  before do
    @user = FactoryBot.create(:user)
    sign_in @user
  end

  describe 'GET #show' do
    it 'showアクションにリクエストを送ると正常にレスポンスが返ってくる' do
      get user_path(@user)
      expect(response.status).to eq(200)
    end
    it 'showアクションにリクエストを送るとレスポンスにユーザー名が含まれる' do
      get user_path(@user)
      expect(response.body).to include(@user.name)
    end
  end

  describe 'POST #create（新規登録）' do
    it 'admin を送っても管理者にならない' do
      sign_out @user
      post user_registration_path, params: {
        user: { name: 'てすと', email: 'new-user@example.com', password: 'abc12345',
                password_confirmation: 'abc12345', admin: true }
      }
      expect(User.find_by!(email: 'new-user@example.com').admin).to be false
    end
  end
end
