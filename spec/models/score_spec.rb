require 'rails_helper'

RSpec.describe Score do
  # 単語 5 つ（各 3 文字）、全部 5 秒以内、打ちまちがい 0 回 → 500 + 150 + 250 + 200 = 1100 点
  let(:metrics) { { word_count: 5, char_count: 15, word_seconds: [3, 4, 5, 2, 1], miss_count: 0 } }

  describe '.calculate' do
    it 'ことばの数・文字の数・はやうち・まちがいなしを足した点数と、その内訳を返す' do
      result = described_class.calculate(**metrics)
      expect(result[:points]).to eq 1100
      expect(result[:breakdown]).to eq [
        { label: 'ことばの数', detail: '5 × 100', points: 500 },
        { label: '文字の数', detail: '15 × 10', points: 150 },
        { label: 'はやうち', detail: '5 × 50', points: 250 },
        { label: 'まちがいなし', detail: '', points: 200 }
      ]
    end

    it 'はやうちは、5 秒以内に打てた単語だけを数え、秒数が分からない単語（nil）は数えない' do
      result = described_class.calculate(**metrics, word_seconds: [5, 6, nil, 2, 10])
      expect(result[:fast_word_count]).to eq 2
      expect(result[:breakdown]).to include({ label: 'はやうち', detail: '2 × 50', points: 100 })
    end

    it '打ちまちがいが 1〜2 回なら 100 点、3 回以上ならボーナスなし（減点はしない）' do
      expect(described_class.calculate(**metrics, miss_count: 2)[:breakdown].last)
        .to eq({ label: 'まちがい 2 回', detail: '', points: 100 })
      result = described_class.calculate(**metrics, miss_count: 3)
      expect(result[:points]).to eq 900
      expect(result[:breakdown].map { |item| item[:label] }).not_to include(a_string_starting_with('まちがい'))
    end

    it '星は 800 点で 2 つ、1500 点で 3 つ。それより少なければ 1 つ。ひとことも星の数で変わる' do
      low = described_class.calculate(word_count: 1, char_count: 3, word_seconds: [10], miss_count: 5)
      expect(low.values_at(:points, :stars, :message)).to eq [130, 1, 'よくできました']
      expect(described_class.calculate(**metrics).values_at(:stars, :message)).to eq [2, 'すごい！']
      high = described_class.calculate(word_count: 10, char_count: 30, word_seconds: [1] * 10, miss_count: 0)
      expect(high.values_at(:points, :stars, :message)).to eq [2000, 3, 'さいこう！']
    end
  end

  describe '.record' do
    it '計算した点数と、点数のもとになった数を保存する' do
      user = FactoryBot.create(:user)
      score = described_class.record(user:, **metrics)
      expect(score).to be_persisted
      expect(score.attributes.symbolize_keys.slice(:points, :stars, :word_count, :char_count, :fast_word_count, :miss_count))
        .to eq(points: 1100, stars: 2, word_count: 5, char_count: 15, fast_word_count: 5, miss_count: 0)
      expect(user.scores).to eq [score]
    end
  end
end
