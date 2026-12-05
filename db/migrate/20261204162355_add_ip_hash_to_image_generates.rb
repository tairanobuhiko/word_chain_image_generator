class AddIpHashToImageGenerates < ActiveRecord::Migration[8.0]
  def change
    # 回数の上限を数えるための、アクセス元の IP アドレスのハッシュ（元の IP アドレスには戻せない）
    add_column :image_generates, :ip_hash, :string
    add_index :image_generates, [:ip_hash, :created_at]
    add_index :image_generates, :created_at
  end
end
