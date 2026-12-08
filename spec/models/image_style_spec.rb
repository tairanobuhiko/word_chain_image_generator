require 'rails_helper'

# 画像生成のプロンプトに足す画風（#111）
RSpec.describe ImageStyle do
  it '10 の画風があり、どれも英語のプロンプトと、子どもに見せる名前をもつ' do
    expect(described_class::ALL.map(&:key)).to eq %w[block pixel real manga ehon iroenpitsu nendo stained uchu pastel]
    expect(described_class::ALL.map(&:label)).to eq %w[ブロックの世界 ドット絵のゲーム リアル まんが えほん いろえんぴつ ねんどの人形 ステンドグラス うちゅう パステルのゆめ]
    expect(described_class::ALL.map(&:prompt)).to all(match(/\A[ -~]+\z/)) # 英語（ASCII）だけ
  end

  it 'プロンプトに、ゲームやキャラクターの作品名を入れない（そっくりな絵や、安全の仕組みで止められるのを防ぐ）' do
    names = /minecraft|dragon quest|final fantasy|pok[eé]mon|zelda|mario|disney|ghibli/i
    expect(described_class::ALL.map(&:prompt)).to all(satisfy { |prompt| !prompt.match?(names) })
  end

  describe '.resolve' do
    it '画風のキーを渡すと、その画風を返す' do
      expect(described_class.resolve('manga').label).to eq 'まんが'
    end

    it '「おまかせ」（random）や、知らないキー・空のときは、一覧からランダムに選ぶ' do
      allow(described_class).to receive(:random).and_return(described_class.find('uchu'))
      ['random', 'unknown', nil, ''].each do |key|
        expect(described_class.resolve(key).key).to eq 'uchu'
      end
    end
  end
end
