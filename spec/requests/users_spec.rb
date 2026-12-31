require 'rails_helper'

RSpec.describe "Users", type: :request do
  let(:user) { create(:user) }

  describe "GET /users" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        get users_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "ユーザー一覧が表示される" do
        create(:user, name: "たなか", bio: "ラーメンが好き")
        get users_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("ユーザーを探す", "たなか", "ラーメンが好き")
      end

      it "名前で絞り込める" do
        create(:user, name: "たなか")
        create(:user, name: "さとう")
        get users_path, params: { q: "たな" }
        expect(response.body).to include("たなか")
        expect(response.body).not_to include("さとう")
      end

      it "当てはまる人がいなければメッセージが出る" do
        get users_path, params: { q: "いない人" }
        expect(response.body).to include("当てはまるユーザーは見つかりませんでした")
      end

      it "投稿が多い順に並ぶ" do
        few = create(:user, name: "すくない")
        many = create(:user, name: "おおい")
        create(:review, user: few)
        create_list(:review, 3, user: many)
        get users_path
        expect(response.body.index("おおい")).to be < response.body.index("すくない")
      end

      it "フォロー中ではフォローしている人だけが出る" do
        followed = create(:user, name: "フォロー済み")
        create(:user, name: "知らない人")
        user.follow(followed)
        get users_path, params: { sort: "following" }
        expect(response.body).to include("フォロー済み")
        expect(response.body).not_to include("知らない人")
      end

      it "知らない並び順が来たら投稿が多い順にする" do
        get users_path, params: { sort: "unknown" }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(aria-current="page" class="shrink-0 h-10 px-4 inline-flex items-center rounded-full border text-sm transition bg-gray-900))
      end
    end
  end

  describe "GET /users/:id" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        get user_path(user)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "自分のプロフィールには編集ボタンが出て、フォローボタンは出ない" do
        get user_path(user)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("プロフィールを編集")
        expect(response.body).not_to include(user_follow_path(user))
      end

      it "ほかの人のプロフィールにはフォローボタンが出る" do
        other = create(:user)
        get user_path(other)
        expect(response.body).to include(user_follow_path(other))
        expect(response.body).not_to include("プロフィールを編集")
      end

      it "利用開始の月・投稿数・よく行くジャンル・レビューが出る" do
        other = create(:user, created_at: Time.zone.local(2026, 5, 10))
        ramen = create(:genre, name: "ラーメン")
        create_list(:review, 2, user: other, genre: ramen, shop: create(:shop, name: "麺屋こがね"))
        get user_path(other)
        expect(response.body).to include("2026年5月から利用", "よく行くジャンル", "ラーメン", "麺屋こがね")
        expect(response.body).to match(%r{<dd class="text-lg font-bold text-gray-800">2</dd>})
      end

      it "存在しないユーザーならユーザー一覧に戻す" do
        get user_path(id: 0)
        expect(response).to redirect_to(users_path)
      end
    end
  end

  describe "GET /users/edit" do
    it "ログインしていればプロフィール編集が表示される" do
      user.update!(bio: "よろしく")
      sign_in user
      get edit_user_registration_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("プロフィール編集", "よろしく", %(data-char-count-max-value="500"), %(for="user_avatar"))
    end
  end
end
