require 'rails_helper'

RSpec.describe "Maps", type: :request do
  describe "GET /maps" do
    it "ログインなしでもマップが表示される" do
      get maps_path
      expect(response).to have_http_status(:ok)
    end

    it "レビューのあるお店がリストに表示され、地図ズーム用のボタンと「レビューを見る」リンクがある" do
      review = create(:review, shop: create(:shop, name: "麺屋こがね"))
      get maps_path
      expect(response.body).to include("麺屋こがね")
      expect(response.body).to include(%(data-zoom-to="#{review.shop_id}"))
      expect(response.body).to match(%r{<a [^>]*href="#{review_path(review)}"[^>]*>レビューを見る ›</a>})
    end

    it "レビューのないお店は表示されない" do
      create(:shop, name: "レビューなし店")
      get maps_path
      expect(response.body).not_to include("レビューなし店")
    end

    it "お店がなければ空のメッセージが出る" do
      get maps_path
      expect(response.body).to include("まだお店がありません")
    end

    it "店名にタグが含まれていても、HTMLとしてもJSONとしてもそのまま埋め込まれない" do
      create(:review, shop: create(:shop, name: "<script>alert(1)</script>"))
      get maps_path
      expect(response.body).not_to include("<script>alert(1)</script>")
      expect(response.body).to include("&lt;script&gt;alert(1)&lt;/script&gt;")
      expect(response.body).to include('\u003cscript\u003ealert(1)\u003c/script\u003e')
    end
  end
end
