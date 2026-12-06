require 'rails_helper'

RSpec.describe 'スコア', type: :request do
  let(:metrics) { { word_count: 5, char_count: 15, word_seconds: [3, 4, 5, 2, 1], miss_count: 0 } }

  def post_score(params)
    post scores_path, params: params.to_json, headers: { 'CONTENT_TYPE' => 'application/json' }
  end

  context 'ログインしている場合' do
    let(:user) { FactoryBot.create(:user) }

    before { sign_in user }

    it '打った記録から点数・星・ひとこと・内訳を返し、スコアを保存する' do
      expect { post_score(metrics) }.to change(user.scores, :count).by(1)
      expect(response.status).to eq 200
      body = response.parsed_body
      expect(body.slice('points', 'stars', 'message', 'saved')).to eq(
        'points' => 1100, 'stars' => 2, 'message' => 'すごい！', 'saved' => true
      )
      expect(body['breakdown'].first).to eq('label' => 'ことばの数', 'detail' => '5 × 100', 'points' => 500)
    end

    it '秒数が分からない単語（null）があっても受け取り、分かった単語だけで、はやうちを数える' do
      post_score(metrics.merge(word_seconds: [3, nil, 5, nil, 1]))
      expect(response.status).to eq 200
      expect(Score.last.fast_word_count).to eq 3
    end
  end

  context 'ログインしていない（ゲスト）場合' do
    it '点数は返すが保存せず、ログインすると記録が残ることを伝える' do
      expect { post_score(metrics) }.not_to change(Score, :count)
      expect(response.status).to eq 200
      expect(response.parsed_body.slice('points', 'saved', 'guest')).to eq('points' => 1100, 'saved' => false, 'guest' => true)
    end
  end

  context '打った記録が正しくない場合' do
    before { sign_in FactoryBot.create(:user) }

    {
      '単語の数が 0' => { word_count: 0, char_count: 0, word_seconds: [] },
      '単語の数が 51（しりとりの上限を超える）' => { word_count: 51, char_count: 153, word_seconds: [1] * 51 },
      '文字の数が単語の数より少ない' => { char_count: 4 },
      '文字の数が 1 単語 20 文字の上限を超える' => { char_count: 101 },
      '単語ごとの秒数が、単語の数より多い' => { word_seconds: [1] * 6 },
      '秒数がマイナス' => { word_seconds: [-1, 2, 3, 4, 5] },
      '打ちまちがいの回数がマイナス' => { miss_count: -1 },
      '数ではない値' => { word_count: 'たくさん' }
    }.each do |name, override|
      it "#{name}なら、400 を返して保存しない" do
        expect { post_score(metrics.merge(override)) }.not_to change(Score, :count)
        expect(response.status).to eq 400
      end
    end
  end
end
