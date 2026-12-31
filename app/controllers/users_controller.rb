class UsersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_user, only: :show

  def index
    @sort = User::INDEX_SORTS.include?(params[:sort]) ? params[:sort] : "posts"
    @query = params[:q].to_s.strip
    users = User.ransack(name_cont: @query).result
    @users = users.sorted_for_index(@sort, current_user).with_attached_avatar.page(params[:page]).per(12)
    @summaries = User.card_summaries(@users)
    current_user.following.load # フォローボタンで1人ずつ問い合わせないように先に読み込む
  end

  def show
    @reviews = @user.reviews.includes(:shop, :genre, image_attachment: :blob)
                    .order(created_at: :desc).page(params[:page]).per(12)
    @top_genres = @user.top_genres(3)
  end

  private

  def set_user
    @user = User.find_by(id: params[:id])
    redirect_to users_path, alert: "ユーザーが見つかりませんでした" if @user.nil?
  end
end
