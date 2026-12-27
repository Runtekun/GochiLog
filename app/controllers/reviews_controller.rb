require "open-uri"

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
    # 新しいShopを作成してからReviewを作成
    @shop = Shop.create!(
      name: params[:shop_name],
      latitude: params[:latitude],
      longitude: params[:longitude],
      address: params[:address]
    )

    @review = @shop.reviews.build(review_params)
    @review.user = current_user

    # Shopの写真URLが提供されている場合は、レビューに写真を添付
    attach_shop_photo(@review, params[:shop_photo_url])

    if @review.save
      redirect_to reviews_path, notice: "レビューを投稿しました！"
    else
      @shop.destroy
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    @review.shop.update(
      name: params[:shop_name],
      latitude: params[:latitude],
      longitude: params[:longitude],
      address: params[:address]
    ) if params[:shop_name].present? || params[:latitude].present?

    if @review.update(review_params)
      # Shopの写真URLが提供されている場合は、レビューの写真を更新
      replace_shop_photo(@review, params[:shop_photo_url]) unless params[:review][:image].present?
      redirect_to @review, notice: "レビューを更新しました！"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    # レビューを削除すると同時に関連するShopも削除
    @review.shop.destroy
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

  def attach_shop_photo(review, url)
    return if review.image.attached? || url.blank?
    review.image.attach(io: URI.open(url), filename: "shop_photo.jpg", content_type: "image/jpeg")
  rescue StandardError
    # 写真取得失敗時はそのまま続行
  end

  def replace_shop_photo(review, url)
    return if url.blank?
    review.image.purge if review.image.attached?
    review.image.attach(io: URI.open(url), filename: "shop_photo.jpg", content_type: "image/jpeg")
  rescue StandardError => e
    Rails.logger.error "replace_shop_photo failed: #{e.message}"
  end
end
