# しりとり画像ジェネレーター

しりとりをローマ字で打つと、つないだことばから AI が 1 枚の絵を作るタイピング練習アプリです。
「どんな絵ができるかな」という楽しみを入り口に、小学校低学年の子どもがローマ字入力を覚えられるように作りました。

**URL:** https://word-chain-image-generator.onrender.com/ （ログインしなくても遊べます）

<img src="docs/images/play.gif" alt="りんご、ゴリラ、ラッパ、パセリ、リスとローマ字で打ち、画像生成ボタンで絵ができるまでの流れ" width="640">

## 目次

- [あそびかた](#あそびかた)
- [画面](#画面)
- [機能一覧](#機能一覧)
- [開発した背景](#開発した背景)
- [工夫したポイント](#工夫したポイント)
- [使っている技術](#使っている技術)
- [構成図](#構成図)
- [データベース](#データベース)
- [手元で動かす](#手元で動かす)
- [テストの流し方](#テストの流し方)
- [本番への公開](#本番への公開)

## あそびかた

1. しりとりのことばを、ローマ字で打って Enter（return）キーを押します。例: `ringo` → 「りんご」
2. space キーを押すと、ひらがなとカタカナが切り替わります。例: `gorira` → space → 「ゴリラ」
3. 前のことばの最後の文字から始まることばを、つないでいきます。「ん」で終わるとゲーム終了です
4. ことばを 5 つ以上つないで［画像生成］を押すと、つないだことばから絵ができます
5. ゲームの終わりに、点数と星（3 段階）が出ます

## 画面

| できた絵と点数 | スマホの画面 |
| :---: | :---: |
| <img src="docs/images/image-modal.jpg" alt="ゴリラがりんごとパセリを持つ絵と、点数・星・内訳が出たモーダル画面" width="480"> | <img src="docs/images/smartphone.jpg" alt="スマホの幅で、画面のキーボードからしりとりを打っているところ" width="220"> |

## 機能一覧

### タイピングとしりとり

| 機能 | 内容 |
| --- | --- |
| ローマ字入力 | PC のキーボードでも、画面のキーボード（スマホ向け）でも打てる。PC がかな入力モードのままでもローマ字で打てる |
| 指のガイド | キーを押すと、そのキーを押す指を手の絵で教える |
| ナビゲート | 次に打てるキーを、押す指の色で光らせる |
| ローマ字表・あそびかた | 画面の左下のボタンから、いつでも開ける |
| しりとりの判定 | 前のことばとのつながり、同じことばの使い回し、「ん」で終わったかを見る。「しゃ」のような小さい字や「ー」で終わることばにも対応 |
| タイム | ゲーム全体のタイムと、ことばごとにかかった秒数を出す |
| 点数 | ことばの数・文字の数・はやうち（5 秒以内）・まちがいの少なさから点数と星を出す |
| 知らせ | 打ちまちがいやしりとりの決まりに合わないときに、キーボードの上に吹き出しで知らせる |
| ホーム画面に置く | スマホのホーム画面に置くと、アプリのように開ける（PWA） |

### しりとりの決まり（右上のメニューで選ぶ）

| 決まり | 選べるもの | はじめの値 |
| --- | --- | --- |
| 1 文字禁止 | ON / OFF | ON |
| 辞書にない言葉禁止 | ON / OFF | ON |
| 時間制限（ことば 1 つごと。時間切れでゲーム終了） | なし / 10 秒 / 30 秒 / 60 秒 | なし |
| 文字数しばり | なし / 2〜5 文字以上 | なし |
| お題を出す（ゲームごとにランダムで 1 つ） | ON / OFF | OFF |

メニューでは、タイピングの音の ON / OFF と、絵を作っているあいだに流す音も選べます。

### 画像生成

| 機能 | 内容 |
| --- | --- |
| 絵を作る | つないだことばを英語にして、Azure OpenAI（gpt-image-1.5）に絵を頼む |
| えのふんいき | 「ブロックの世界」「えほん」「まんが」など 10 種類と、ランダムに選ぶ「おまかせ」 |
| 不適切なことばのチェック | 絵を頼む前に、不適切なことばが入っていないかを確かめる |
| 1 日の回数の上限 | ゲストは 1 日 3 回（アクセス元ごと）、ログインした人は 1 日 10 回、サイト全体で 1 日 50 回。残りの回数を画面に出す |
| できた絵 | ダウンロードと、X（Twitter）への共有ができる |
| みんなの作品展 | みんなの作った絵を新しい順に見られる |

### ゲストとログインした人のちがい

| できること | ゲスト | ログインした人 |
| --- | :---: | :---: |
| しりとり・画像生成・みんなの作品展 | ○ | ○ |
| 1 日に作れる絵の数 | 3 回 | 10 回 |
| マイページ（自分の作った絵の一覧） | × | ○ |
| 自分の作った絵の削除 | × | ○ |
| 点数の記録（さいこう点と直近 10 回の履歴） | × | ○ |

管理者は、1 日の回数の上限（サイト全体の 50 回は除く）がなく、どの絵でも削除できます。

## 開発した背景

2020 年より小学生から対象にラップトップ端末が貸与され幼少期から IT リテラシーが求められる時代になりました。
PC を扱うためには基本的なキーボードタイピングが必要で、我が子に対し早いうちからキーボードタイピングを覚えさせることが大切だと考える親御さんも多くいます。
実際に私の長女がローマ字タイピングの習得ができず、かと言って「練習するのもつまらない！ローマ字も覚えたくない！！」
といった課題を抱えておりました...
ローマ字そのものを教えることはできるがなんとか主体的に学習につながる環境づくりをサポートできないか。
といった考えから **`子供たちがローマ字入力でのキーボードタイピングを習得しやすく、楽しく学べる環境を提供してITリテラシー向上のきっかけになることで世の中への貢献になれば`** という想いで企画、開発に至りました。

## 工夫したポイント

- **スマホでも遊べる**: 画面のキーボードを用意し、PC を持っていない外出先でも練習できるようにしました。連打で画面がズームしないようにもしています。
- **打ち方を目で覚えられる**: 押す指の手の絵と、次に打てるキーを指の色で光らせるナビゲートで、ローマ字表を見なくても打てるようにしました。
- **しりとりの細かい決まり**: 「しゃ」のような小さい字や「ー」で終わることばのとき、次のことばの頭の文字を正しく決めます（例: 「ゃ」で始まることばを求めない）。
- **でたらめなことばを弾く**: 3 つの辞書（IPAdic・JMdict・SudachiDict）から取り出した 33 万語ほどの読みで、ことばが本当にあるかを確かめます。「ねこ＋ぱんち」のように 2 つのことばをつないだものも通します。
- **子どもに見せる絵の安全**: 絵を頼む前に不適切なことばを弾き、Azure の安全の仕組みで止められたときは、子ども向けのことばで「ちがうことばで試してね」と伝えます。
- **費用を抑える**: 1 日の回数の上限を、ゲスト・ログインした人・サイト全体の 3 段階で決めています。ゲストのアクセス元は元に戻せない形（HMAC-SHA256）に変えてから記録します。
- **点数の計算はサーバーで**: 画面からは打った記録だけを送り、点数はサーバーで計算するので、画面をいじって点数を変えられません。
- **テストで外部のサービスを呼ばない**: 絵の生成・翻訳・不適切なことばのチェックは、テストのときは決まった返事を返すようにし、外部のサービスに左右されずにテストが通るようにしました。

## 使っている技術

| 分野 | 使っているもの |
| --- | --- |
| フロントエンド | HTML / CSS、Tailwind CSS、JavaScript（importmap） |
| バックエンド | Ruby 3.4.13、Rails 8.0、Devise（ログイン）、Pagy（ページ分け） |
| データベース | 本番: PostgreSQL（Supabase）、開発とテスト: MySQL |
| 画像の保存先 | 本番: Supabase Storage（S3 互換の窓口から Active Storage で使う）、開発: 手元の `storage/` フォルダ |
| サーバー | Render（無料プラン）、前に Cloudflare |
| 画像生成 | Azure OpenAI（gpt-image-1.5） |
| 翻訳・不適切なことばのチェック | Google Apps Script（自作の API） |
| しりとりの辞書 | IPAdic、JMdict、SudachiDict small（出どころと決まりは [vendor/dictionary/README.md](vendor/dictionary/README.md)） |
| 共有 | X（Twitter）の投稿画面へのリンク、TinyURL（短い URL を作る） |
| アクセス解析 | Google Analytics |
| テスト | RSpec、Capybara、Selenium（Chrome）、WebMock、FactoryBot |
| CI / CD | CI: GitHub Actions、CD: Render |

## 構成図

```mermaid
flowchart LR
  user["遊ぶ人<br>（PC・スマホのブラウザ）"]
  cf["Cloudflare"]
  subgraph render["Render"]
    app["Rails アプリ"]
  end
  subgraph supabase["Supabase"]
    db[("PostgreSQL")]
    storage[("Storage<br>（できた絵）")]
  end
  gas["Google Apps Script<br>（翻訳・不適切なことばのチェック）"]
  azure["Azure OpenAI<br>（gpt-image-1.5）"]
  tiny["TinyURL"]

  user --> cf --> app
  app --> db
  app --> storage
  app --> gas
  app --> azure
  app --> tiny
```

絵ができるまでの流れ:

1. 画面から、つないだことばと「えのふんいき」をサーバーに送る
2. サーバーが、1 日の回数の上限と、ことばの形（ひらがな・カタカナだけか、5 つ以上か）を確かめる
3. Google Apps Script で不適切なことばがないかを確かめ、ことばを英語にする
4. 英語にしたことばと「えのふんいき」の説明を Azure OpenAI に送り、絵を受け取る
5. 絵を Supabase Storage に保存し、記録を PostgreSQL に残して、画面に絵を返す

## データベース

```mermaid
erDiagram
  users ||--o{ image_generates : "作った絵"
  users ||--o{ scores : "点数の記録"

  users {
    string name "ユーザー名（6 文字まで）"
    string email
    string encrypted_password
    boolean admin "管理者か"
  }
  image_generates {
    text word_chain "つないだことば"
    text prompt "英語にしたことば"
    integer http_status "200 はできた、102 は生成中"
    string generate_model
    string image_style "えのふんいき"
    string ip_hash "アクセス元（元に戻せない形）"
  }
  scores {
    integer points
    integer stars
    integer word_count
    integer char_count
    integer fast_word_count
    integer miss_count
  }
```

- ログインしていない人の絵は、ゲスト用のユーザー（メールアドレスが `guest@example.invalid`）に保存します
- 絵のファイルは Active Storage のテーブル（`active_storage_*`）でつなぎます

## 手元で動かす

Mac で動かす手順です。ターミナルを開いて、上から順に打ちます。

### 1. 用意するもの

| もの | 版 | 入れ方の例 |
| --- | --- | --- |
| Ruby | 3.4.13（`.ruby-version` に書いてある版） | `rbenv install 3.4.13` |
| MySQL | 5.7 系（CI と同じ） | Homebrew など |
| ImageMagick | 7 系 | `brew install imagemagick` |
| Google Chrome | 新しいもの | テスト（画面の操作）で使う |

データベースの設定（`config/database.yml`）は、次のつなぎ方になっています。手元の MySQL のユーザーやパスワードが違うときは、このファイルを手元だけ書き換えます（書き換えたものはコミットしないでください）。

| 使う場面 | ユーザー | パスワード | つなぐ先 |
| --- | --- | --- | --- |
| 開発（development） | root | なし | localhost |
| テスト（test） | root | root | 127.0.0.1 |

### 2. コードを持ってきて、部品を入れる

```zsh
git clone https://github.com/tairanobuhiko/word_chain_image_generator.git
cd word_chain_image_generator
bundle install
```

### 3. 環境変数を書く

`.env.example` を写して `.env` を作り、エディタで開いて値を書き込みます。`.env` は git に入らないので、秘密の値を書いてもコミットされません。

```zsh
cp .env.example .env
```

| 名前 | 中身 | 手元で要るか |
| --- | --- | --- |
| `AZURE_OPENAI_IMAGE_API_KEY` | Azure OpenAI のキー | 要る（ないとサーバーが起動しても絵を作れない） |
| `AZURE_OPENAI_IMAGE_ENDPOINT` | Azure OpenAI の gpt-image-1.5 の画像生成の URL | 要る |
| `DATABASE_URL` | PostgreSQL につなぐ URL | 本番だけ |
| `SUPABASE_S3_ENDPOINT` | Supabase Storage の S3 互換の窓口の URL | 本番だけ |
| `SUPABASE_S3_REGION` | Supabase Storage のリージョン | 本番だけ |
| `SUPABASE_S3_ACCESS_KEY_ID` | Supabase Storage のアクセスキー | 本番だけ |
| `SUPABASE_S3_SECRET_ACCESS_KEY` | Supabase Storage のシークレットキー | 本番だけ |

本番の値は、`.env` ではなく Render の画面（Environment）に書きます。

### 4. データベースを作る

```zsh
bin/rails db:create
bin/rails db:schema:load
```

ログインしていない人が絵を作るには、ゲスト用のユーザーが要ります。次の 1 行で作ります（パスワードは使わないので、ランダムな値にしています）。

```zsh
bin/rails runner 'User.create!(name: "ゲスト", email: User::GUEST_EMAIL, password: "#{SecureRandom.alphanumeric(16)}1a")'
```

### 5. 起動する

```zsh
bin/dev
```

ブラウザで http://localhost:3000 を開くと、ゲーム画面が出ます。止めるときは、ターミナルで Ctrl + C を押します。

`bin/dev` は、サーバーと Tailwind CSS の組み立てを一緒に動かします（中身は `Procfile.dev`）。

## テストの流し方

テスト用のデータベースを作ってから、すべてのテストを流します。

```zsh
RAILS_ENV=test bin/rails db:create db:schema:load
AZURE_OPENAI_IMAGE_API_KEY=dummy AZURE_OPENAI_IMAGE_ENDPOINT=https://dummy.openai.azure.com/ bundle exec rspec
```

- テストでは外部のサービスを呼ばないので、Azure のキーはダミーの値で動きます
- 1 つのファイルだけ流すときは、`bundle exec rspec spec/models/score_spec.rb` のようにファイルを指定します
- 画面を操作するテスト（`spec/system/`）は、Chrome を画面なし（ヘッドレス）で動かします
- GitHub に push したり PR を作ったりすると、GitHub Actions でもテストが流れます（`.github/workflows/rails.ci.yml`）

## 本番への公開

- 公開先は Render です。Render の画面で自動公開（Auto-Deploy）が ON になっていれば、main にマージすると公開されます。OFF のときは、Render の画面の［Manual Deploy］から公開します
- 公開のときに Render は `bin/render-build.sh` を動かし、部品を入れて、CSS などを組み立て、データベースの定義を新しくします（`db:migrate`）
