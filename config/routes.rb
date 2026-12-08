Rails.application.routes.draw do
  devise_for :users
  get 'games/index'
  get 'games/term_of_service'
  get 'games/privacy_policy'
  post 'games/create', to: 'games#create'
  get 'images/gallery', to: 'images#gallery'
  root to: 'games#index'
  get 'kana', to: 'games#kana'
  get 'words/check', to: 'words#check' # 辞書にあることばか（#113） # 隠しモード。かな入力（IME）で単語を打てる。リンクはどこにも置かない（#95）
  resources :images, only: [:index, :destroy, :show]
  resources :users, only: :show
  resources :scores, only: :create
  # PWA（#104）。ホーム画面に置くためのアプリ情報と service worker（app/views/pwa/）
  get 'manifest' => 'rails/pwa#manifest', as: :pwa_manifest
  get 'service-worker' => 'rails/pwa#service_worker', as: :pwa_service_worker
end
