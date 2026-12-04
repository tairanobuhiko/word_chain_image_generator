require 'rails_helper'
require 'webmock/rspec'

describe GamesController, type: :request do
  before do
    @user = FactoryBot.create(:user)
    sign_in @user
    dummy_b64 = Base64.strict_encode64(File.read('public/images/test_image.jpg'))
    stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
      .to_return(
        status: 200,
        body: { created: Time.now.to_i, data: [{ b64_json: dummy_b64 }] }.to_json,
        headers: { 'Content-Type' => 'application/json' }
      )
  end

  describe 'GET /games' do
    it 'indexアクションにリクエストするとレスポンスが返却される' do
      get games_index_path
      expect(response.status).to eq 200
    end
  end

  describe 'POST /games' do
    it 'createアクションにリクエストするとレスポンスが返却される' do
      words = %W[\u30EA\u30B9 \u30B9\u30A4\u30AB \u30AB\u30A8\u30EB \u30EB\u30D3\u30FC \u30D3\u30FC\u30EB]
      post games_create_path, params: { words:, user_id: @user.id }
      expect(response.status).to eq 200
    end

    context 'ログインしていない場合' do
      before do
        sign_out @user
        allow(WordFilterService).to receive(:filter_words) { |words| words }
        allow(TranslationService).to receive(:translate).and_return('squirrel')
      end

      it 'ゲストのメールアドレスのユーザーに保存される' do
        guest = FactoryBot.create(:user, :guest)
        post games_create_path, params: { words: %w[りす すいか] }
        expect(response.status).to eq 200
        expect(ImageGenerate.last.user).to eq guest
      end

      it 'ゲストのユーザーがいないときは、Azure を呼ばずにエラーにする' do
        post games_create_path, params: { words: %w[りす すいか] }
        expect(response.status).to eq 500
        expect(ImageGenerate.count).to eq 0
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end
    end

    context 'CSRF トークンがない場合' do
      around do |example|
        ActionController::Base.allow_forgery_protection = true
        example.run
      ensure
        ActionController::Base.allow_forgery_protection = false
      end

      it '画像を作らずに断る' do
        post games_create_path, params: { words: %w[りす すいか] }
        expect(response.status).to eq 422
        expect(ImageGenerate.count).to eq 0
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end
    end

    context '単語が正しくない場合' do
      def post_words(words)
        post games_create_path, params: { words: }.to_json, headers: { 'CONTENT_TYPE' => 'application/json' }
      end

      shared_examples '400 を返し、画像を作らない' do
        it do
          post_words(words)
          expect(response.status).to eq 400
          expect(ImageGenerate.count).to eq 0
          expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
        end
      end

      context 'words がない' do
        let(:words) { nil }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context 'words が配列ではない' do
        let(:words) { 'りす' }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '単語が 0 個' do
        let(:words) { [] }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '単語が 51 個' do
        let(:words) { ['りす'] * 51 }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '21 文字の単語がある' do
        let(:words) { ['あ' * 21] }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '漢字の単語がある' do
        let(:words) { %w[りす 西瓜] }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '英語の文がある' do
        let(:words) { ['りす', 'draw a weapon'] }
        it_behaves_like '400 を返し、画像を作らない'
      end
    end

    context '単語の数と長さが上限ちょうどの場合' do
      it '画像を作る' do
        allow(WordFilterService).to receive(:filter_words) { |words| words }
        allow(TranslationService).to receive(:translate).and_return('squirrel')
        words = ["#{'ア' * 19}ー"] * 49 + ['ゔぁ']
        post games_create_path, params: { words: }.to_json, headers: { 'CONTENT_TYPE' => 'application/json' }
        expect(response.status).to eq 200
        expect(ImageGenerate.count).to eq 1
      end
    end

    context '画像生成に失敗した場合' do
      before do
        allow(WordFilterService).to receive(:filter_words) { |words| words }
        allow(TranslationService).to receive(:translate).and_return('squirrel')
      end

      it 'Azure の安全チェックで止められたら、ちがうことばで試すよう伝える' do
        body = { error: { code: 'moderation_blocked' } }.to_json
        stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))
          .to_return(status: 400, body:, headers: { 'Content-Type' => 'application/json' })
        post games_create_path, params: { words: %w[りす すいか] }
        error = response.parsed_body['error']
        expect(error).to include('ちがうことばで試してね')
        expect(error).not_to include('ステータスコード')
        expect(ImageGenerate.last.http_status).to eq 400
      end

      it 'そのほかのエラーでは、時間をおいて試すよう伝える' do
        stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
        post games_create_path, params: { words: %w[りす すいか] }
        error = response.parsed_body['error']
        expect(error).to include('時間をおいてもう一度試してね')
        expect(error).not_to include('ステータスコード')
      end
    end

    context '不適切語チェックができなかった場合' do
      it '画像を作らずに 503 を返す' do
        allow(WordFilterService).to receive(:filter_words).and_return(nil)
        post games_create_path, params: { words: %w[りす すいか] }
        expect(response.status).to eq 503
        expect(ImageGenerate.count).to eq 0
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end
    end
  end
end
