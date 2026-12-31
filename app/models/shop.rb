class Shop < ApplicationRecord
    has_many :reviews, dependent: :destroy

    validates :name, presence: true
    validates :latitude, presence: true
    validates :longitude, presence: true
    validates :place_id, uniqueness: true, allow_nil: true

    # 投稿・編集で選ばれたお店を返す。
    # Google の候補から選んだ（place_id がある）なら、同じお店を使い回して重複を作らない
    def self.find_or_build_for(place_id:, name:, latitude:, longitude:, address:)
      attrs = { name: name, latitude: latitude, longitude: longitude, address: address }
      return new(attrs) if place_id.blank?

      find_by(place_id: place_id) || new(attrs.merge(place_id: place_id))
    end

    # 編集フォームの値が、今のお店と違うお店を指しているか
    def different_from?(place_id:, name:, latitude:, longitude:)
      return place_id != self.place_id if place_id.present?

      self.place_id.present? || name != self.name ||
        latitude.to_f != self.latitude || longitude.to_f != self.longitude
    end

    # どのレビューにも使われなくなったら消す
    def destroy_if_unused
      destroy if reviews.reload.none?
    end

    # マップ表示用：位置とレビューがあるお店を、表示に必要な関連と一緒に読み込む
    scope :for_map, -> {
      where(latitude: -90..90, longitude: -180..180)
        .where(id: Review.select(:shop_id))
        .includes(reviews: [ :genre, { image_attachment: :blob } ])
    }

    # マップのリスト用に、評価の高い順（同点なら新しい順）に並べる
    def self.ranked_for_map
      for_map.to_a.sort_by { |shop| [ -shop.average_rating, -shop.featured_review.created_at.to_i ] }
    end

    # レビューの平均評価（小数1桁）
    def average_rating
      return 0.0 if reviews.empty?
      (reviews.sum(&:rating).to_f / reviews.size).round(1)
    end

    # リストやピンに代表として出すレビュー（いちばん新しいもの）
    def featured_review
      reviews.max_by(&:created_at)
    end

    # Ransackで検索可能な属性を指定するメソッド
    def self.ransackable_attributes(auth_object = nil)
      [ "id", "name", "latitude", "longitude", "created_at", "updated_at" ]
    end

    # Ransackで検索可能な関連を指定するメソッド
    def self.ransackable_associations(auth_object = nil)
      [ "reviews" ]
    end
end
