class ReviewsController < ApplicationController
  # 一覧（お店を探す）だけはログインなしで見られる
  before_action :authenticate_user!, except: [ :index ]
  before_action :set_review, only: [ :show ]
  before_action :correct_user, only: [ :edit, :update, :destroy ]
  before_action :set_genres, only: [ :new, :create, :edit, :update ]


  def index
    @q = Review.ransack(params[:q])
    @reviews = @q.result.with_card_assets.order(created_at: :desc).page(params[:page]).per(12)
    @genres = Genre.order(:id)

    # 検索・絞り込みをしていないときだけ「棚」を出す
    @filtering = @q.conditions.any? || @q.sorts.any?
    unless @filtering
      @top_reviews = Review.with_card_assets.highly_rated.limit(5)
      if user_signed_in? && current_user.following.exists?
        @following_reviews = Review.with_card_assets.by_users(current_user.following).limit(5)
      end
    end

    # ユーザー関連はログイン必須なので、未ログインの人にはユーザー名の候補を出さない
    @autocomplete_items = Shop.pluck(:name) + Genre.pluck(:name)
    @autocomplete_items += User.pluck(:name) if user_signed_in?
  end

  def show
    @comments = @review.comments.includes(user: { avatar_attachment: :blob }).order(created_at: :desc)
    @same_genre_reviews = Review.same_genre_as(@review).with_card_assets.limit(4)
  end

  def new
    @review = Review.new
  end

  def create
    @review = current_user.reviews.build(review_params)
    @review.shop = Shop.find_or_build_for(**shop_params)

    if save_review_with_shop
      redirect_to reviews_path, notice: "レビューを投稿しました！"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    old_shop = @review.shop
    @review.assign_attributes(review_params)
    # 別のお店が選ばれたら、お店そのものは書き換えずに、レビューが指すお店を差し替える
    # （同じお店のほかのレビューまで変わらないように）
    @review.shop = Shop.find_or_build_for(**shop_params) if shop_selection_present? && old_shop.different_from?(**shop_params.except(:address))

    if save_review_with_shop
      old_shop.destroy_if_unused if @review.shop != old_shop
      redirect_to @review, notice: "レビューを更新しました！"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    # お店はほかのレビューと共有しているので、どのレビューにも使われなくなったときだけ消す
    shop = @review.shop
    @review.destroy
    shop.destroy_if_unused
    redirect_to reviews_path, notice: "レビューを削除しました。"
  end

  private

  def set_review
    @review = Review.find_by(id: params[:id])
    if @review.nil?
      redirect_to reviews_path, alert: "このレビューは削除されました"
    end
  end

  # 編集・更新・削除は投稿した本人だけができる
  def correct_user
    @review = current_user.reviews.find_by(id: params[:id])
    redirect_to reviews_path, alert: "他のユーザーのレビューは編集・削除できません" unless @review
  end

  def review_params
    params.require(:review).permit(:body, :rating, :image, :genre_id)
  end

  def set_genres
    @genres = Genre.all
  end

  # 新しいお店ならお店も一緒に保存する。どちらかが保存できなければ両方取り消す
  def save_review_with_shop
    saved = ActiveRecord::Base.transaction do
      shop_ok = @review.shop.persisted? || @review.shop.save
      raise ActiveRecord::Rollback unless shop_ok && @review.save
      true
    end
    return true if saved

    @review.valid?
    @review.errors.add(:base, "お店の場所を、候補から選ぶか地図で指定してください") if @review.shop&.errors&.any?
    false
  end

  # フォームで選ばれたお店の情報
  def shop_params
    {
      place_id: params[:place_id].presence,
      name: params[:shop_name],
      latitude: params[:latitude],
      longitude: params[:longitude],
      address: params[:address]
    }
  end

  def shop_selection_present?
    params[:shop_name].present? && params[:latitude].present? && params[:longitude].present?
  end
end
