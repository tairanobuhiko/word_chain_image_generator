require 'rails_helper'

# README（#91）。画像が見られなくなったり、今の作りと合わない記述が残ったりしないことを確かめる
RSpec.describe 'README.md' do
  let(:readme) { Rails.root.join('README.md').read }
  # Markdown の画像（![...](...)）と HTML の img タグの src
  let(:image_paths) { readme.scan(/!\[[^\]]*\]\(([^)\s]+)/).flatten + readme.scan(/<img[^>]*src="([^"]+)"/).flatten }

  it '画像がある' do
    expect(image_paths).not_to be_empty
  end

  it '画像は外部のサービスを指さず、リポジトリの中のファイルを指す' do
    expect(image_paths).to all(start_with('docs/images/'))
  end

  it '指している画像のファイルがリポジトリの中にある' do
    image_paths.each do |path|
      expect(Rails.root.join(path)).to exist, "#{path} がない"
    end
  end

  it '目次がある' do
    expect(readme).to include('## 目次')
  end

  it '構成の図（Mermaid）がある' do
    expect(readme).to include('```mermaid')
  end

  it 'もう使っていない仕組みの名前が残っていない' do
    %w[gyazo Stable\ Diffusion StableDiffusion Hugging\ Face DALL-E AWS\ S3 STABLE_DIFFUSION_API_KEY].each do |word|
      expect(readme).not_to match(/#{Regexp.escape(word)}/i), "#{word} が残っている"
    end
  end

  it '今の版の Ruby と Rails が書いてある' do
    expect(readme).to include("Ruby #{RUBY_VERSION}")
    expect(readme).to include("Rails #{Rails.version.split('.').first(2).join('.')}")
  end

  it '画像生成とストレージの環境変数の名前が、コードと同じ' do
    names = %w[AZURE_OPENAI_IMAGE_API_KEY AZURE_OPENAI_IMAGE_ENDPOINT
               SUPABASE_S3_ENDPOINT SUPABASE_S3_REGION SUPABASE_S3_ACCESS_KEY_ID SUPABASE_S3_SECRET_ACCESS_KEY DATABASE_URL]
    code = [Rails.root.join('app/services/gpt_image_service.rb'), Rails.root.join('config/storage.yml'),
            Rails.root.join('config/database.yml')].map(&:read).join
    names.each do |name|
      expect(code).to include(name), "#{name} がコードにない"
      expect(readme).to include(name), "#{name} が README にない"
    end
  end

  it 'テストの流し方が書いてある' do
    expect(readme).to include('bundle exec rspec')
  end
end
