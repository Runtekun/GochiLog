class Notification < ApplicationRecord
  belongs_to :visitor, class_name: "User"
  belongs_to :visited, class_name: "User"
  belongs_to :review, optional: true
  belongs_to :comment, optional: true
  belongs_to :follow, class_name: "Relationship", optional: true

  KINDS = %w[like comment follow].freeze

  # 種類で絞り込む（決めた種類以外ならすべて）
  scope :of_kind, ->(kind) { KINDS.include?(kind) ? where(action: kind) : all }

  # 一覧で並べるまとまり。開く前に未読だったものは「新着」
  def period_label(unread_ids, now = Time.current)
    return "新着" if unread_ids.include?(id)
    return "今日" if created_at >= now.beginning_of_day
    return "今週" if created_at >= now.beginning_of_week
    "それ以前"
  end

  # 通知作成後に受信者へリアルタイム通知をブロードキャストする
  after_create_commit :broadcast_notification

  private

  def broadcast_notification
    unread_count = visited.passive_notifications.where(checked: false).count
    NotificationsChannel.broadcast_to(visited, { unread_count: unread_count })
  end
end
