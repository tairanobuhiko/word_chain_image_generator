class ImageGenerate < ApplicationRecord
  has_one_attached :image
  belongs_to :user

  PROCESSING_STATUS = 102 # Azure の応答を待っている「生成中」の記録。回数の上限に数える

  validates :word_chain, :prompt, :http_status, presence: true

  # 削除できるのは、画像の持ち主と管理者だけ
  def deletable_by?(user)
    user == self.user || user.admin?
  end
end
