require 'rails_helper'

RSpec.describe User, type: :model do
  describe "バリデーション" do
    it "有効なユーザーは保存できる" do
      user = build(:user)
      expect(user).to be_valid
    end

    it "名前がない場合は無効" do
      user = build(:user, name: nil)
      expect(user).not_to be_valid
    end

    it "名前が31文字以上の場合は無効" do
      user = build(:user, name: "a" * 31)
      expect(user).not_to be_valid
    end

    it "名前が重複している場合は無効" do
      create(:user, name: "テストユーザー")
      user = build(:user, name: "テストユーザー")
      expect(user).not_to be_valid
    end

    it "メールアドレスがない場合は無効" do
      user = build(:user, email: nil)
      expect(user).not_to be_valid
    end

    it "メールアドレスが重複している場合は無効" do
      create(:user, email: "test@example.com")
      user = build(:user, email: "test@example.com")
      expect(user).not_to be_valid
    end

    it "パスワードが5文字以下の場合は無効" do
      user = build(:user, password: "abc12", password_confirmation: "abc12")
      expect(user).not_to be_valid
    end

    it "自己紹介が501文字以上の場合は無効" do
      user = build(:user, bio: "a" * 501)
      expect(user).not_to be_valid
    end
  end

  describe "アソシエーション" do
    it "ユーザーを削除するとレビューも削除される" do
      user = create(:user)
      create(:review, user: user)
      expect { user.destroy }.to change(Review, :count).by(-1)
    end
  end

  describe "#following?" do
    it "フォローしているユーザーに対してtrueを返す" do
      user = create(:user)
      other = create(:user)
      user.follow(other)
      expect(user.following?(other)).to be true
    end

    it "フォローしていないユーザーに対してfalseを返す" do
      user = create(:user)
      other = create(:user)
      expect(user.following?(other)).to be false
    end
  end

  describe "ユーザー一覧・プロフィール用" do
    let(:viewer) { create(:user) }
    let(:ramen) { create(:genre, name: "ラーメン") }
    let(:cafe) { create(:genre, name: "カフェ") }

    def attach_photo(review)
      review.image.attach(io: File.open(Rails.root.join("app/assets/images/ogp.png")), filename: "ogp.png", content_type: "image/png")
      review
    end

    describe ".sorted_for_index" do
      it "posts は投稿が多い順に並べる" do
        few = create(:user)
        many = create(:user)
        create(:review, user: few)
        create_list(:review, 2, user: many)
        expect(User.where(id: [ few.id, many.id ]).sorted_for_index("posts", viewer)).to eq [ many, few ]
      end

      it "new は登録が新しい順に並べる" do
        old = create(:user, created_at: 2.days.ago)
        recent = create(:user, created_at: 1.hour.ago)
        expect(User.where(id: [ old.id, recent.id ]).sorted_for_index("new", viewer)).to eq [ recent, old ]
      end

      it "following は自分がフォローしている人だけを返す" do
        followed = create(:user)
        create(:user)
        viewer.follow(followed)
        expect(User.sorted_for_index("following", viewer)).to eq [ followed ]
      end
    end

    describe ".card_summaries" do
      it "投稿数・フォロワー数・よく行くジャンル2つ・写真のある新しいレビュー3件をまとめて返す" do
        user = create(:user)
        create_list(:review, 2, user: user, genre: ramen)
        create(:review, user: user, genre: cafe)
        create(:review, user: user, genre: create(:genre))
        photos = 4.times.map { |i| attach_photo(create(:review, user: user, created_at: i.days.ago)) }
        viewer.follow(user)

        summary = User.card_summaries([ user ])[user.id]
        expect(summary.posts_count).to eq 8
        expect(summary.followers_count).to eq 1
        expect(summary.top_genres).to eq [ [ ramen, 2 ], [ cafe, 1 ] ]
        expect(summary.recent_reviews).to eq photos.first(3)
      end

      it "投稿もフォロワーもいなければ0と空を返す" do
        user = create(:user)
        summary = User.card_summaries([ user ])[user.id]
        expect([ summary.posts_count, summary.followers_count, summary.top_genres, summary.recent_reviews ]).to eq [ 0, 0, [], [] ]
      end
    end

    describe "#top_genres" do
      it "投稿の多いジャンルを件数つきで多い順に返す" do
        user = create(:user)
        create(:review, user: user, genre: cafe)
        create_list(:review, 3, user: user, genre: ramen)
        create(:review, user: user, genre: nil)
        expect(user.top_genres).to eq [ [ ramen, 3 ], [ cafe, 1 ] ]
      end
    end
  end
end
