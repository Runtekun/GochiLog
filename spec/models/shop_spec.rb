require 'rails_helper'

RSpec.describe Shop, type: :model do
  describe "バリデーション" do
    it "有効な店舗は保存できる" do
      shop = build(:shop)
      expect(shop).to be_valid
    end

    it "名前がない場合は無効" do
      shop = build(:shop, name: nil)
      expect(shop).not_to be_valid
    end

    it "緯度がない場合は無効" do
      shop = build(:shop, latitude: nil)
      expect(shop).not_to be_valid
    end

    it "経度がない場合は無効" do
      shop = build(:shop, longitude: nil)
      expect(shop).not_to be_valid
    end
  end

  describe "アソシエーション" do
    it "店舗を削除するとレビューも削除される" do
      shop = create(:shop)
      create(:review, shop: shop)
      expect { shop.destroy }.to change(Review, :count).by(-1)
    end
  end

  describe "マップ用" do
    it ".for_map はレビューのあるお店だけを返す" do
      with_review = create(:review).shop
      create(:shop)
      expect(Shop.for_map).to eq [ with_review ]
    end

    it ".for_map は緯度・経度がありえない値のお店を除く" do
      valid = create(:review).shop
      create(:review).shop.update_columns(latitude: 23.0, longitude: 234.0)
      expect(Shop.for_map).to eq [ valid ]
    end

    it ".ranked_for_map は平均評価の高い順に並べる" do
      low = create(:review, rating: 3).shop
      high = create(:review, rating: 5).shop
      expect(Shop.ranked_for_map).to eq [ high, low ]
    end

    it "#average_rating はレビューの平均を小数1桁で返す" do
      shop = create(:shop)
      create(:review, shop: shop, rating: 5)
      create(:review, shop: shop, rating: 4)
      expect(shop.reload.average_rating).to eq 4.5
    end

    it "#featured_review はいちばん新しいレビューを返す" do
      shop = create(:shop)
      create(:review, shop: shop, created_at: 2.days.ago)
      recent = create(:review, shop: shop, created_at: 1.day.ago)
      expect(shop.reload.featured_review).to eq recent
    end
  end

  describe "place_id でのまとめ" do
    let(:attrs) { { name: "麺屋こがね", latitude: 35.68, longitude: 139.76, address: "東京都渋谷区" } }

    it "同じ place_id のお店は作れない" do
      create(:shop, place_id: "ChIJ_koga")
      expect(build(:shop, place_id: "ChIJ_koga")).not_to be_valid
    end

    it "place_id がないお店はいくつでも作れる" do
      create(:shop, place_id: nil)
      expect(build(:shop, place_id: nil)).to be_valid
    end

    it ".find_or_build_for は同じ place_id のお店があればそれを返す" do
      shop = create(:shop, place_id: "ChIJ_koga")
      expect(Shop.find_or_build_for(place_id: "ChIJ_koga", **attrs)).to eq shop
    end

    it ".find_or_build_for は place_id がなければ新しいお店を返す" do
      shop = Shop.find_or_build_for(place_id: nil, **attrs)
      expect(shop).to be_new_record
      expect(shop.name).to eq "麺屋こがね"
    end

    describe "#different_from?" do
      let(:shop) { create(:shop, place_id: "ChIJ_koga", latitude: 35.68, longitude: 139.76, name: "麺屋こがね") }

      it "同じ place_id なら同じお店" do
        expect(shop.different_from?(place_id: "ChIJ_koga", name: "麺屋こがね", latitude: "35.68", longitude: "139.76")).to be false
      end

      it "違う place_id なら別のお店" do
        expect(shop.different_from?(place_id: "ChIJ_other", name: "麺屋こがね", latitude: "35.68", longitude: "139.76")).to be true
      end

      it "place_id のあるお店から、地図で場所を動かしたら別のお店" do
        expect(shop.different_from?(place_id: nil, name: "麺屋こがね", latitude: "35.69", longitude: "139.76")).to be true
      end
    end
  end
end
