class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  has_many :image_generates, dependent: :destroy
  has_many :scores, dependent: :destroy
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  GUEST_EMAIL = 'guest@example.invalid'.freeze # ログインしていない人の画像を保存するユーザー

  def self.guest
    find_by(email: GUEST_EMAIL)
  end

  def guest?
    email == GUEST_EMAIL
  end

  validates :name, presence: true, length: { maximum: 6, message: 'ユーザー名は7文字未満で入力してください' }
  PASSWORD_REGEX = /\A(?=.*?[a-z])(?=.*?\d)[a-z\d]+\z/i
  validates :password, format: { with: PASSWORD_REGEX, message: '数字と文字列を一つ以上組み合わせてください' }
end
