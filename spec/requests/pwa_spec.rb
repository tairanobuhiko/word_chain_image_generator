require 'rails_helper'

# PWA にして、スマホのホーム画面からアプリのように開けるようにする（#104）
RSpec.describe 'PWA', type: :request do
  # PNG の横幅と高さ（ファイルの先頭の IHDR に書いてある）
  def png_size(path)
    File.binread(path, 8, 16).unpack('NN')
  end

  describe 'アプリ情報（manifest）' do
    let(:manifest) do
      get '/manifest.json'
      response.parsed_body
    end

    it '名前・短い名前・はじめに開くページ・アドレスバーのない表示・色を返す' do
      expect(manifest).to include(
        'name' => 'しりとり画像ジェネレーター',
        'short_name' => 'しりとり画像',
        'start_url' => '/',
        'scope' => '/',
        'display' => 'standalone',
        'theme_color' => '#ff69b4'
      )
    end

    it 'アイコンは 192px と 512px があり、512px は切り抜き（maskable）にも使える' do
      icons = manifest['icons'].map { |icon| icon.values_at('src', 'sizes', 'purpose') }
      expect(icons).to contain_exactly(
        ['/icon-192.png', '192x192', 'any'],
        ['/icon-512.png', '512x512', 'any'],
        ['/icon-512.png', '512x512', 'maskable']
      )
    end

    it 'アイコンのファイルがあり、書いてある大きさの PNG になっている' do
      manifest['icons'].each do |icon|
        width, height = icon['sizes'].split('x').map(&:to_i)
        expect(png_size(Rails.public_path.join(icon['src'].delete_prefix('/')))).to eq([width, height]), icon['src']
      end
    end
  end

  describe 'service worker' do
    it 'JavaScript として返し、通信を横取りせず、何も手元に残さない' do
      get '/service-worker.js'
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq 'text/javascript'
      expect(response.body).not_to match(/addEventListener\(\s*["']fetch/)
      expect(response.body).not_to include('caches.')
    end
  end

  describe 'iPhone のホーム画面用のアイコン' do
    it 'apple-touch-icon は 180px の PNG（前は中身が空のファイルだった）' do
      %w[apple-touch-icon.png apple-touch-icon-precomposed.png].each do |name|
        expect(png_size(Rails.public_path.join(name))).to eq([180, 180]), name
      end
    end
  end

  describe 'ページの頭（head）' do
    before { get root_path }

    it 'アプリ情報・iPhone 用のアイコン・アプリの色を指している' do
      expect(response.body).to include('<link rel="manifest" href="/manifest.json">')
      expect(response.body).to include('<link rel="apple-touch-icon" href="/apple-touch-icon.png">')
      expect(response.body).to include('<meta name="theme-color" content="#ff69b4">')
      expect(response.body).to include('<meta name="apple-mobile-web-app-title" content="しりとり画像">')
    end
  end
end
