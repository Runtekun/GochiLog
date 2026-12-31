require 'rails_helper'

# お店の写真（Google）は、ブラウザが Google から直接取りに行く。
# サーバー側では、取りに行くための目印（place_id）が正しく画面に入っているかを確かめる
RSpec.describe "お店の写真", type: :request do
  let(:user) { create(:user) }
  let(:google_shop) { create(:shop, name: "麺屋こがね", place_id: "ChIJ_koga") }
  let(:plain_shop) { create(:shop, name: "地図で選んだ店", place_id: nil) }

  def attach_photo(review)
    review.image.attach(io: File.open(Rails.root.join("app/assets/images/ogp.png")), filename: "mine.png", content_type: "image/png")
    review
  end

  describe "一覧のカード" do
    it "place_id のあるお店のカードは、Google の写真を取りに行く" do
      create(:review, shop: google_shop)
      get reviews_path
      expect(response.body).to include(%(data-controller="shop-photo" data-shop-photo-place-id-value="ChIJ_koga"))
    end

    it "place_id のないお店のカードは、Google に取りに行かない" do
      create(:review, shop: plain_shop)
      get reviews_path
      expect(response.body).not_to include(%(data-controller="shop-photo"))
    end

    it "ページに Google Maps のキーを置く" do
      get reviews_path
      expect(response.body).to include(%(<meta name="google-maps-api-key"))
    end
  end

  describe "詳細ページ" do
    before { sign_in user }

    it "place_id のあるお店なら「お店の写真」のスライドを用意する" do
      review = create(:review, shop: google_shop)
      get review_path(review)
      expect(response.body).to include("お店の写真", %(data-controller="shop-photos" data-shop-photos-place-id-value="ChIJ_koga"))
    end

    it "place_id のないお店にはスライドを出さない" do
      review = create(:review, shop: plain_shop)
      get review_path(review)
      expect(response.body).not_to include("data-shop-photos-place-id-value")
    end

    it "投稿者の写真があれば、上の写真は投稿者の写真のまま" do
      review = attach_photo(create(:review, shop: google_shop))
      get review_path(review)
      expect(response.body).not_to include(%(data-shop-photo-place-id-value))
    end

    it "投稿者の写真がなければ、上の写真にお店の写真を出す" do
      review = create(:review, shop: google_shop)
      get review_path(review)
      expect(response.body).to include(%(data-shop-photo-place-id-value="ChIJ_koga"))
    end
  end
end
