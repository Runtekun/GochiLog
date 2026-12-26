require 'rails_helper'

RSpec.describe ReviewsHelper, type: :helper do
  describe "#review_area" do
    it "東京23区は区を返す" do
      expect(helper.review_area("日本、〒150-0002 東京都渋谷区渋谷2-1-1")).to eq "渋谷区"
    end

    it "区のない市は市を返す" do
      expect(helper.review_area("日本、〒192-0083 東京都八王子市旭町1-1")).to eq "八王子市"
    end

    it "「京都府」の「都」に引っかからない" do
      expect(helper.review_area("日本、〒600-8216 京都府京都市下京区東塩小路町")).to eq "京都市"
    end

    it "北海道は市を返す" do
      expect(helper.review_area("日本、〒060-0001 北海道札幌市中央区北1条西")).to eq "札幌市"
    end

    it "住所が空なら nil" do
      expect(helper.review_area(nil)).to be_nil
      expect(helper.review_area("")).to be_nil
    end
  end
end
