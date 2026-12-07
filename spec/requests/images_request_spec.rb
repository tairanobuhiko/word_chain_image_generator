require 'rails_helper'

RSpec.describe 'Images', type: :request do
  before do
    @image = FactoryBot.create(:image_generate)
    sign_in @image.user
  end

  # 単語の並びは、単語ごとのチップで出る（#90）
  def expect_word_chips(body)
    @image.word_chain.split(',').map(&:strip).each do |word|
      expect(body).to include(%(<span class="word-chain__chip">#{word}</span>))
    end
  end

  describe 'GET #gallery' do
    it 'galleryアクションへリクエストをすると正常にレスポンスが返ってくる' do
      get images_gallery_path
      expect(response.status).to eq(200)
    end
    it 'galleryアクションへリクエストするとレスポンスにしりとりの結果が存在する' do
      get images_gallery_path
      expect_word_chips(response.body)
    end
    it 'galleryアクションへリクエストするとレスポンスに画像が存在する' do
      get images_gallery_path
      image_url = rails_blob_url(@image.image, only_path: true)
      expect(response.body).to include(image_url)
    end
  end

  describe 'GET #show' do
    it 'showアクションにリクエストすると正常にレスポンスが返ってくる' do
      get image_path(@image)
      expect(response.status).to eq(200)
    end
    it 'showアクションにリクエストするとレスポンスにしりとりの単語が含まれる' do
      get image_path(@image)
      expect_word_chips(response.body)
    end
    it 'showアクションにリクエストするとレスポンスに画像が含まれる' do
      get image_path(@image)
      image_url = rails_blob_url(@image.image, only_path: true)
      expect(response.body).to include(image_url)
    end
    it 'showアクションにリクエストするとレスポンスに画像生成した作者が含まれる' do
      get image_path(@image)
      expect(response.body).to include(@image.user.name)
    end
    it 'ログイン状態でshowアクションにリクエストするとレスポンスに削除ボタンが含まれる' do
      get image_path(@image)
      expect(response.body).to include('削除')
    end
    it 'ログアウト状態でshowアクションにリクエストするとレスポンスに削除ボタンが含まれない' do
      sign_out @image.user
      get image_path(@image)
      expect(response.body).not_to include('削除')
    end
    it '持ち主ではないユーザーにはレスポンスに削除ボタンが含まれない' do
      sign_in FactoryBot.create(:user)
      get image_path(@image)
      expect(response.body).not_to include('削除')
    end
    it '管理者には他人の画像でもレスポンスに削除ボタンが含まれる' do
      sign_in FactoryBot.create(:user, admin: true)
      get image_path(@image)
      expect(response.body).to include('削除')
    end
  end

  describe 'DELETE #destroy' do
    it '画像が削除される' do
      expect do
        delete image_path(@image), headers: { 'HTTP_REFERER' => image_path(@image) }
      end.to change(ImageGenerate, :count).by(-1)
    end
    it 'ログアウト状態では画像が削除されない' do
      sign_out @image.user
      expect do
        delete image_path(@image), headers: { 'HTTP_REFERER' => image_path(@image) }
      end.not_to change(ImageGenerate, :count)
    end
    it '持ち主ではないユーザーでは画像が削除されない' do
      sign_in FactoryBot.create(:user)
      expect do
        delete image_path(@image), headers: { 'HTTP_REFERER' => image_path(@image) }
      end.not_to change(ImageGenerate, :count)
      expect(response.status).to eq(403)
    end
    it '管理者は他人の画像を削除できる' do
      sign_in FactoryBot.create(:user, admin: true)
      expect do
        delete image_path(@image), headers: { 'HTTP_REFERER' => image_path(@image) }
      end.to change(ImageGenerate, :count).by(-1)
    end
    it 'id が 1 のユーザーでも、管理者でなければ他人の画像を削除できない' do
      first_user = User.find_by(id: 1) || FactoryBot.create(:user, id: 1)
      other_image = FactoryBot.create(:image_generate)
      sign_in first_user
      expect do
        delete image_path(other_image), headers: { 'HTTP_REFERER' => image_path(other_image) }
      end.not_to change(ImageGenerate, :count)
      expect(response.status).to eq(403)
    end
  end
end
