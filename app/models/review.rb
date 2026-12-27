class Review < ApplicationRecord
    belongs_to :user
    belongs_to :shop
    belongs_to :genre, optional: true
    has_one_attached :image
    has_many :likes, dependent: :destroy
    has_many :comments, dependent: :destroy

    # カード表示に必要な関連をまとめて読み込む（N+1対策）
    scope :with_card_assets, -> { includes(:shop, :genre, image_attachment: :blob, user: { avatar_attachment: :blob }) }
    # 星4以上を評価の高い順に
    scope :highly_rated, -> { where(rating: 4..).order(rating: :desc, created_at: :desc) }
    # 指定したユーザーたちの投稿を新しい順に
    scope :by_users, ->(users) { where(user_id: users.select(:id)).order(created_at: :desc) }
    # 同じジャンルの他のレビューを新しい順に（ジャンルなしなら空）
    scope :same_genre_as, ->(review) {
      review.genre_id ? where(genre_id: review.genre_id).where.not(id: review.id).order(created_at: :desc) : none
    }

    validates :body, presence: true
    validates :rating, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 5 }

    # Ransackで検索可能な属性と関連を指定するメソッド
    def self.ransackable_attributes(auth_object = nil)
      [ "body", "created_at", "genre_id", "id", "rating", "shop_id", "updated_at", "user_id" ]
    end

    # Ransackで検索可能な関連を指定するメソッド
    def self.ransackable_associations(auth_object = nil)
      [ "shop", "user", "genre" ]
    end
end
