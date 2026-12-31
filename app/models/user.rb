class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable,
         # OmniAuthを使用するためのモジュールを追加
         :omniauthable, omniauth_providers: %i[google_oauth2]

  # ユーザーロールの定義（一般ユーザーと管理者）
  enum :role, { general: 0, admin: 1 }

  has_many :reviews, dependent: :destroy
  has_many :likes, dependent: :destroy
  has_many :active_notifications, class_name: "Notification", foreign_key: "visitor_id", dependent: :destroy
  has_many :passive_notifications, class_name: "Notification", foreign_key: "visited_id", dependent: :destroy
  has_many :active_relationships, class_name: "Relationship", foreign_key: "follower_id", dependent: :destroy
  has_many :passive_relationships, class_name: "Relationship", foreign_key: "followed_id", dependent: :destroy
  has_many :following, through: :active_relationships, source: :followed
  has_many :followers, through: :passive_relationships, source: :follower
  has_one_attached :avatar

  validates :name, length: { maximum: 30 }, presence: true, uniqueness: true
  validates :email, length: { maximum: 255 }, presence: true, uniqueness: true
  validates :password, length: { minimum: 6 }, presence: true, if: :password_required?
  validates :bio, length: { maximum: 500 }, allow_blank: true

  # フォロー機能のメソッド
  def follow(other_user)
    active_relationships.create(followed: other_user)
  end

  # フォロー解除機能のメソッド
  def unfollow(other_user)
    active_relationships.find_by(followed: other_user)&.destroy
  end

  # フォローしているかどうかを判断するメソッド
  def following?(other_user)
    following.include?(other_user)
  end

  # ---- ユーザー一覧・プロフィール用 ----

  INDEX_SORTS = %w[posts new following].freeze

  # 一覧の並び順。posts: おすすめ（投稿が多い順） / new: 新しく登録した順 / following: 自分がフォローしている人だけ
  def self.sorted_for_index(sort, viewer)
    case sort
    when "new"
      order(created_at: :desc)
    when "following"
      where(id: viewer.following.select(:id)).order(created_at: :desc)
    else
      order(Arel.sql("(SELECT COUNT(*) FROM reviews WHERE reviews.user_id = users.id) DESC"), created_at: :desc)
    end
  end

  # 一覧のカードに出す情報
  CardSummary = Data.define(:posts_count, :followers_count, :top_genres, :recent_reviews)

  # 表示するユーザーの分をまとめて集計する（1人ずつ数えるとN+1になるため）
  # top_genres は [ジャンル, 件数] を多い順に2つ、recent_reviews は写真のある新しいレビュー3件
  def self.card_summaries(users)
    ids = users.map(&:id)
    posts = Review.where(user_id: ids).group(:user_id).count
    followers = Relationship.where(followed_id: ids).group(:followed_id).count
    genre_counts = Review.where(user_id: ids).where.not(genre_id: nil).group(:user_id, :genre_id).count
    genres = Genre.where(id: genre_counts.keys.map(&:last).uniq).index_by(&:id)
    photos = Review.where(user_id: ids).joins(:image_attachment)
                   .includes(image_attachment: :blob).order(created_at: :desc).group_by(&:user_id)

    users.to_h do |user|
      tops = genre_counts.select { |(user_id, _), _| user_id == user.id }
                         .sort_by { |(_, genre_id), count| [ -count, genre_id ] }
                         .first(2).map { |(_, genre_id), count| [ genres[genre_id], count ] }
      [ user.id, CardSummary.new(posts_count: posts.fetch(user.id, 0),
                                 followers_count: followers.fetch(user.id, 0),
                                 top_genres: tops,
                                 recent_reviews: photos.fetch(user.id, []).first(3)) ]
    end
  end

  # よく投稿しているジャンルを [ジャンル, 件数] で多い順に返す
  def top_genres(limit = 3)
    counts = reviews.where.not(genre_id: nil).group(:genre_id).count
                    .sort_by { |genre_id, count| [ -count, genre_id ] }.first(limit)
    genres = Genre.where(id: counts.map(&:first)).index_by(&:id)
    counts.map { |genre_id, count| [ genres[genre_id], count ] }
  end

  # Ransackで検索可能な属性を指定するメソッド
  def self.ransackable_attributes(auth_object = nil)
    [ "id", "name", "created_at", "updated_at" ]
  end

  # Ransackで検索可能な関連を指定するメソッド
  def self.ransackable_associations(auth_object = nil)
    [ "reviews" ]
  end

  # Googleからの認証情報をもとにユーザーを検索するか、新規ユーザーを作成するクラスメソッド
  def self.from_omniauth(auth)
    user = where(provider: auth.provider, uid: auth.uid).first_or_create do |user|
      user.email = auth.info.email
      user.name = auth.info.name
      user.password = Devise.friendly_token[0, 20]
    end

    # 初回ログイン時にGoogleのプロフィール画像をアバターとして保存
    if user.persisted? && !user.avatar.attached? && auth.info.image.present?
      image = RemoteImage.fetch(auth.info.image)
      user.avatar.attach(io: image.io, filename: "avatar_#{auth.uid}#{File.extname(image.filename)}", content_type: image.content_type) if image
    end

    user
  end

  # ユーザーがプロフィールを更新する際に、現在のパスワードを要求するかどうかを判断するメソッド
  def password_required?
    new_record? || password.present? || password_confirmation.present?
  end
end
