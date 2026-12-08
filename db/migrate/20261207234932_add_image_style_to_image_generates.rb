class AddImageStyleToImageGenerates < ActiveRecord::Migration[8.0]
  def change
    add_column :image_generates, :image_style, :string
  end
end
