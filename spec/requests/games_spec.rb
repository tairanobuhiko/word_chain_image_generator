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
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        expect(response.status).to eq 200
        expect(ImageGenerate.last.user).to eq guest
      end

      it 'ゲストのユーザーがいないときは、Azure を呼ばずにエラーにする' do
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        expect(response.status).to eq 500
        expect(ImageGenerate.count).to eq 0
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end
    end

    context '回数の上限' do
      let!(:guest) { FactoryBot.create(:user, :guest) }
      let(:client_ip) { '203.0.113.5' }

      before do
        allow(WordFilterService).to receive(:filter_words) { |words| words }
        allow(TranslationService).to receive(:translate).and_return('squirrel')
      end

      def post_as_guest(ip)
        sign_out @user
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }, headers: { 'CF-Connecting-IP' => ip }
      end

      it '画像ができると、アクセス元の IP アドレスのハッシュと 200 が保存される' do
        post_as_guest(client_ip)
        record = ImageGenerate.last
        expect(record.user).to eq guest
        expect(record.http_status).to eq 200
        expect(record.ip_hash).to eq GenerationLimit.hash_ip(client_ip)
      end

      it '画像生成に失敗すると、記録は失敗のステータスで残る（生成中のままにならない）' do
        stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
        post_as_guest(client_ip)
        expect(ImageGenerate.last.http_status).to eq 500
      end

      it 'ゲストが同じ IP アドレスで 3 回作ると、4 回目は Azure を呼ばずに「また明日」と返す' do
        3.times { FactoryBot.create(:image_generate, user: guest, ip_hash: GenerationLimit.hash_ip(client_ip)) }
        expect { post_as_guest(client_ip) }.not_to change(ImageGenerate, :count)
        expect(response.status).to eq 429
        expect(response.parsed_body['error']).to include('また明日')
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end

      it 'ゲストでも、違う IP アドレスからならまだ作れる' do
        3.times { FactoryBot.create(:image_generate, user: guest, ip_hash: GenerationLimit.hash_ip(client_ip)) }
        post_as_guest('203.0.113.6')
        expect(response.status).to eq 200
      end

      it 'ログインしているユーザーが 10 回作ると、11 回目は「また明日」と返す' do
        10.times { FactoryBot.create(:image_generate, user: @user) }
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        expect(response.status).to eq 429
        expect(response.parsed_body['error']).to include('また明日')
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end

      context '今日あと何回作れるか（#74）' do
        it 'ゲーム画面に、残りの回数が埋め込まれている' do
          sign_out @user
          get games_index_path, headers: { 'CF-Connecting-IP' => client_ip }
          remaining = Nokogiri::HTML(response.body).at_css('#remaining-count')
          expect(remaining['data-count']).to eq '3'
          expect(remaining['data-reason']).to eq ''
        end

        it '画像ができると、1 回減った残りの回数を返す' do
          post_as_guest(client_ip)
          expect(response.parsed_body['remaining']).to eq('count' => 2, 'reason' => nil)
        end

        it '失敗したときは、残りの回数を減らさずに返す' do
          stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
          post_as_guest(client_ip)
          expect(response.parsed_body['remaining']).to eq('count' => 3, 'reason' => nil)
        end

        it '上限に達しているときは、0 回と理由を返す' do
          3.times { FactoryBot.create(:image_generate, user: guest, ip_hash: GenerationLimit.hash_ip(client_ip)) }
          post_as_guest(client_ip)
          expect(response.parsed_body['remaining']).to eq('count' => 0, 'reason' => 'guest')
        end
      end

      it '上限に達しているときは、不適切語チェックや翻訳の外部サービスも呼ばない' do
        10.times { FactoryBot.create(:image_generate, user: @user) }
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        expect(WordFilterService).not_to have_received(:filter_words)
        expect(TranslationService).not_to have_received(:translate)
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
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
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

      context '単語が 4 個（画像を作れるのは 5 個から #123）' do
        let(:words) { %w[りす すいか かえる るびー] }
        it_behaves_like '400 を返し、画像を作らない'

        it 'ことばを 5 こ つなぐように知らせる' do
          post_words(words)
          expect(response.parsed_body['error']).to include('ことばを 5 こ つなぐと 画像を つくれるよ')
        end
      end

      context '単語が 51 個' do
        let(:words) { ['りす'] * 51 }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '21 文字の単語がある' do
        let(:words) { ['あ' * 21, 'すいか', 'かえる', 'るびー', 'びーる'] } # 5 語にそろえ、数ではなく長さで弾かれることを確かめる
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '漢字の単語がある' do
        let(:words) { %w[りす 西瓜 かえる るびー びーる] }
        it_behaves_like '400 を返し、画像を作らない'
      end

      context '英語の文がある' do
        let(:words) { ['りす', 'draw a weapon', 'かえる', 'るびー', 'びーる'] }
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
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        error = response.parsed_body['error']
        expect(error).to include('ちがうことばで試してね')
        expect(error).not_to include('ステータスコード')
        expect(ImageGenerate.last.http_status).to eq 400
      end

      it 'そのほかのエラーでは、時間をおいて試すよう伝える' do
        stub_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT')).to_return(status: 500, body: '')
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        error = response.parsed_body['error']
        expect(error).to include('時間をおいてもう一度試してね')
        expect(error).not_to include('ステータスコード')
      end
    end

    context '不適切語チェックができなかった場合' do
      it '画像を作らずに 503 を返す' do
        allow(WordFilterService).to receive(:filter_words).and_return(nil)
        post games_create_path, params: { words: %w[りす すいか かえる るびー びーる] }
        expect(response.status).to eq 503
        expect(ImageGenerate.count).to eq 0
        expect(a_request(:post, ENV.fetch('AZURE_OPENAI_IMAGE_ENDPOINT'))).not_to have_been_made
      end
    end
  end
end
