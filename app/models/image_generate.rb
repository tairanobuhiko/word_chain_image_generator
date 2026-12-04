class ImageGenerate < ApplicationRecord
  has_one_attached :image
  belongs_to :user

  validates :word_chain, :prompt, :http_status, presence: true

  # 削除できるのは、画像の持ち主と管理者だけ
  def deletable_by?(user)
    user == self.user || user.admin?
  end
end
