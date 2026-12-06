class UsersController < ApplicationController
  SCORE_HISTORY_LIMIT = 10 # マイページに出すスコアの履歴の数

  def show
    @user = User.find(params[:id])
    @pagy, @images = pagy(@user.image_generates.order('created_at DESC').where(http_status: 200), items: 9)
    # スコアの履歴（#5）は、本人が自分のページを見たときだけ出す
    return unless current_user == @user

    @scores = @user.scores.order(created_at: :desc).limit(SCORE_HISTORY_LIMIT)
    @best_points = @user.scores.maximum(:points)
  end
end
