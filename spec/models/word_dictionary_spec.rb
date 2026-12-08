require 'rails_helper'

# 存在しないことばを弾くための辞書（#113、#124）。IPAdic・JMdict・SudachiDict small の名詞の読み（人名は入れない）
RSpec.describe WordDictionary do
  it '辞書にあることばは、ひらがなでもカタカナでも見つかる' do
    %w[りんご ゴリラ らっぱ きゃべつ メダカ とうきょう].each do |word|
      expect(described_class.include?(word)).to be(true), word
    end
  end

  it '新しめのカタカナのことばや略語も、JMdict と SudachiDict から見つかる（#124）' do
    %w[すらいむ すまほ るっこら らっぱー じるこにあ キメラ].each do |word|
      expect(described_class.include?(word)).to be(true), word
    end
  end

  it 'でたらめな文字の並びは見つからない' do
    %w[りんごぱ かきくけ あああ].each do |word|
      expect(described_class.include?(word)).to be(false), word
    end
  end

  it '辞書のことば 2 つ（短い方 2 文字以上・長い方 3 文字以上）に分けられるつなぎのことばは、通す' do
    %w[いるかしょー しょーたいむ ねこぱんち].each do |word|
      expect(described_class.include?(word)).to be(true), word
    end
  end

  it '「2 文字＋2 文字」や、片方が 1 文字になる分け方しかないものは通さない' do
    %w[ごりらす りんごぱ].each do |word|
      expect(described_class.include?(word)).to be(false), word
    end
  end

  # 手で足す単語のファイル（extra_words.txt）。辞書を作り直しても消えないように、読みの一覧とは別のファイルにする
  describe '手で足す単語' do
    let(:extra_file) { Tempfile.new(['extra_words', '.txt']) }

    before do
      extra_file.write(<<~TEXT)
        # 辞書にないけれど使いたいことば
        ぴよぴよまる

        ポポペペプ
        abc
      TEXT
      extra_file.flush
      stub_const('WordDictionary::EXTRA_PATH', Pathname(extra_file.path))
      described_class.instance_variable_set(:@readings, nil) # 読み込み直す
    end

    after do
      extra_file.close!
      described_class.instance_variable_set(:@readings, nil)
    end

    it 'ひらがなでもカタカナでも書け、辞書の単語と同じように通る' do
      %w[ぴよぴよまる ピヨピヨマル ぽぽぺぺぷ].each do |word|
        expect(described_class.include?(word)).to be(true), word
      end
    end

    it '「#」で始まる行・空の行・かな以外の行は、単語として読まない' do
      expect(described_class.include?('じしょにないけれどつかいたいことば')).to be false
      expect(described_class.include?('abc')).to be false
    end

    it '辞書の読みの一覧の単語も、今までどおり通る' do
      expect(described_class.include?('りんご')).to be true
    end

    it '手で足す単語のファイルがなくても、辞書の読みの一覧だけで動く' do
      stub_const('WordDictionary::EXTRA_PATH', Pathname('/no/such/extra_words.txt'))
      described_class.instance_variable_set(:@readings, nil)
      expect(described_class.include?('りんご')).to be true
      expect(described_class.include?('ぴよぴよまる')).to be false
    end
  end

  it 'かな以外の文字や、空のことばは見つからない' do
    ['林檎', 'abc', '', nil].each do |word|
      expect(described_class.include?(word)).to be(false), word.inspect
    end
  end
end
