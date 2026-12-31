class NotificationsController < ApplicationController
  before_action :authenticate_user!

  # 通知一覧を表示するアクション
  def index
    @kind = Notification::KINDS.include?(params[:kind]) ? params[:kind] : nil
    notifications = current_user.passive_notifications

    # 既読にする前に、未読だったものを覚えておく（画面で「新着」として目立たせる）
    @unread_ids = notifications.where(checked: false).pluck(:id).to_set
    @notifications = notifications.of_kind(@kind)
                                  .includes(:comment, visitor: { avatar_attachment: :blob },
                                                      review: [ :shop, { image_attachment: :blob } ])
                                  .order(created_at: :desc).page(params[:page]).per(20)
    notifications.where(checked: false).update_all(checked: true)
    current_user.following.load # フォローボタンで1人ずつ問い合わせないように先に読み込む
  end

  # すべての通知を既読にするアクション
  def read_all
    current_user.passive_notifications.where(checked: false).update_all(checked: true)
    redirect_to notifications_path
  end
end
