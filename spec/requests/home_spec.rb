require 'rails_helper'

RSpec.describe "Home", type: :request do
  describe "GET /" do
    context "未ログイン" do
      it "お店を探す・新規登録・ログインへのリンクが表示される" do
        get root_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(reviews_path)
        expect(response.body).to include("お店を探す")
        expect(response.body).to include(new_user_registration_path)
        expect(response.body).to include(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in create(:user) }

      it "お店を探すボタンがレビュー一覧につながっている" do
        get root_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("お店を探す")
        expect(response.body).not_to include('href="#"')
      end
    end
  end
end
