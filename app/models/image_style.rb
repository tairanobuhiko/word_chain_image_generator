# 画像生成のプロンプトに足す画風（#111）。子どもが選ぶか、「おまかせ」のときは一覧からランダムに選ぶ
# ゲームやキャラクターの作品名は入れず、見た目を言葉で説明する（そっくりな絵が出たり、Azure の安全の仕組みで止められたりするのを防ぐ）
class ImageStyle
  Style = Data.define(:key, :label, :prompt)

  RANDOM_KEY = 'random'.freeze
  RANDOM_LABEL = 'おまかせ'.freeze

  ALL = [
    Style.new(key: 'block', label: 'ブロックの世界',
              prompt: 'Voxel art style, as if everything were built from cube-shaped blocks.'),
    Style.new(key: 'pixel', label: 'ドット絵のゲーム',
              prompt: 'Pixel art style of a retro fantasy role-playing video game.'),
    Style.new(key: 'real', label: 'リアル',
              prompt: 'Realistic, photo-like style with a soft and friendly mood.'),
    Style.new(key: 'manga', label: 'まんが',
              prompt: 'Japanese manga style with bold black outlines and screentone shading.'),
    Style.new(key: 'ehon', label: 'えほん',
              prompt: "Gentle children's picture book illustration style."),
    Style.new(key: 'iroenpitsu', label: 'いろえんぴつ',
              prompt: "Colored pencil drawing style, like a child's drawing."),
    Style.new(key: 'nendo', label: 'ねんどの人形',
              prompt: 'Claymation style, as if everything were made of modeling clay.'),
    Style.new(key: 'stained', label: 'ステンドグラス',
              prompt: 'Stained glass style with bright colored glass and dark lead lines.'),
    Style.new(key: 'uchu', label: 'うちゅう',
              prompt: 'Set in outer space among stars and planets, science fiction style.'),
    Style.new(key: 'pastel', label: 'パステルのゆめ',
              prompt: 'Dreamy fantasy world in soft pastel colors.')
  ].freeze

  def self.find(key)
    ALL.find { |style| style.key == key }
  end

  # 選んだ画風を返す。「おまかせ」や、知らないキー・空のときはランダムに選ぶ
  def self.resolve(key)
    find(key.to_s) || random
  end

  def self.random
    ALL.sample
  end

  # 記録に残した画風のキーから、子どもに見せる名前を返す。画風の記録がない前の画像では nil
  def self.label_for(key)
    find(key)&.label
  end
end
