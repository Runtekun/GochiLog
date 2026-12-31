require 'rails_helper'

RSpec.describe "Comments", type: :request do
  let(:user) { create(:user) }
  let(:review) { create(:review) }
  let(:turbo_stream) { { "Accept" => "text/vnd.turbo-stream.html" } }

  describe "POST /reviews/:review_id/comments" do
    it "未ログインならログインページにリダイレクトされる" do
      post review_comments_path(review), params: { comment: { body: "おいしそう" } }
      expect(response).to redirect_to(new_user_session_path)
    end

    context "ログイン済み" do
      before { sign_in user }

      it "コメントを投稿すると一覧に足される" do
        expect {
          post review_comments_path(review), params: { comment: { body: "おいしそう" } }, headers: turbo_stream
        }.to change(Comment, :count).by(1)
        expect(response.body).to include(%(<turbo-stream action="prepend" target="comments">), "おいしそう")
      end

      it "空のコメントは保存されず、一覧には足さずにエラーを出す" do
        expect {
          post review_comments_path(review), params: { comment: { body: "" } }, headers: turbo_stream
        }.not_to change(Comment, :count)
        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.body).not_to include(%(action="prepend"))
        expect(response.body).to include(%(target="comment_form"), "コメントを入力してください")
      end

      it "存在しないレビューならレビュー一覧に戻す" do
        post review_comments_path(review_id: 0), params: { comment: { body: "おいしそう" } }, headers: turbo_stream
        expect(response).to redirect_to(reviews_path)
      end
    end
  end

  describe "DELETE /reviews/:review_id/comments/:id" do
    let!(:comment) { create(:comment, review: review, user: user, body: "消すコメント") }

    it "自分のコメントは消せる" do
      sign_in user
      expect {
        delete review_comment_path(review, comment), headers: turbo_stream
      }.to change(Comment, :count).by(-1)
    end

    it "ほかの人のコメントは消せない" do
      sign_in create(:user)
      expect {
        delete review_comment_path(review, comment), headers: turbo_stream
      }.not_to change(Comment, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "存在しないコメントなら404を返す" do
      sign_in user
      delete review_comment_path(review, id: 0), headers: turbo_stream
      expect(response).to have_http_status(:not_found)
    end
  end
end
