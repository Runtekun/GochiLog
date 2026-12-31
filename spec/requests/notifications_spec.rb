require 'rails_helper'

RSpec.describe "Notifications", type: :request do
  let(:user) { create(:user) }
  let(:visitor) { create(:user, name: "たなか") }
  let(:review) { create(:review, user: user, shop: create(:shop, name: "麺屋こがね")) }

  def notify(action, **attrs)
    Notification.create!(visitor: visitor, visited: user, action: action, **attrs)
  end

  it "未ログインならログインページにリダイレクトされる" do
    get notifications_path
    expect(response).to redirect_to(new_user_session_path)
  end

  context "ログイン済み" do
    before { sign_in user }

    it "通知がなければメッセージが出る" do
      get notifications_path
      expect(response.body).to include("まだ通知はありません")
    end

    it "いいね・コメント・フォローの通知が、お店の名前やコメントの中身つきで出る" do
      comment = create(:comment, review: review, user: visitor, body: "プリンが気になります")
      notify("like", review: review)
      notify("comment", review: review, comment: comment)
      notify("follow")
      get notifications_path
      expect(response.body).to include("「麺屋こがね」のレビューにいいねしました",
                                       "「麺屋こがね」のレビューにコメントしました",
                                       "プリンが気になります", "にフォローされました",
                                       user_follow_path(visitor))
    end

    it "種類で絞り込める" do
      notify("like", review: review)
      notify("follow")
      get notifications_path, params: { kind: "follow" }
      expect(response.body).to include("にフォローされました")
      expect(response.body).not_to include("いいねしました")
    end

    it "開く前に未読だったものは新着として目立たせ、開いたあとは既読になる" do
      unread = notify("like", review: review)
      notify("follow", checked: true)
      get notifications_path
      expect(response.body).to include("新着 1件", %(<span class="sr-only">未読</span>))
      expect(response.body.scan(%(<span class="sr-only">未読</span>)).size).to eq 1
      expect(unread.reload.checked).to be true
    end

    it "元のレビューが削除されていてもエラーにならない" do
      notify("like", review_id: 0)
      get notifications_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("削除されたレビューにいいねしました")
    end

    it "同じ人から何度フォローされても、フォローボタンは1つだけ出す" do
      notify("follow", created_at: 2.days.ago)
      notify("follow")
      get notifications_path
      expect(response.body.scan(%(id="follow_#{visitor.id}")).size).to eq 1
    end
  end
end
