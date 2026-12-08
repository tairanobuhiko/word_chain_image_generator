require 'rails_helper'

# 存在しないことばを弾くための辞書（#113）。IPAdic の名詞と、地名・組織などの固有名詞の読み（人名は入れない）
RSpec.describe WordDictionary do
  it '辞書にあることばは、ひらがなでもカタカナでも見つかる' do
    %w[りんご ゴリラ らっぱ きゃべつ メダカ とうきょう].each do |word|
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

  it 'かな以外の文字や、空のことばは見つからない' do
    ['林檎', 'abc', '', nil].each do |word|
      expect(described_class.include?(word)).to be(false), word.inspect
    end
  end
end
