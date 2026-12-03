class ImagesController < ApplicationController
  before_action :authenticate_user!, only: [:destroy]

  def index
    images = ImageGenerate.where(http_status: 200).to_a
    @images = images.sample(5)
  end

  def gallery
    @pagy, @galleries = pagy(ImageGenerate.includes(:user).order('created_at DESC').where(http_status: 200), items: 8)
  end

  def show
    @image = ImageGenerate.find(params[:id])
  end

  def destroy
    image = ImageGenerate.find(params[:id])
    return head :forbidden unless current_user.id == image.user_id || current_user.id == 1 # 1 は管理者

    if image.destroy
      if request.referrer == image_url(image)
        redirect_to root_path
      else
        redirect_to request.referrer
      end
    else
      redirect_to root_path
    end
  end
end
