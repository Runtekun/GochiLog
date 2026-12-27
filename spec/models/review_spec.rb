require 'rails_helper'

RSpec.describe Review, type: :model do
  describe "バリデーション" do
    it "有効なレビューは保存できる" do
      review = build(:review)
      expect(review).to be_valid
    end

    it "本文がない場合は無効" do
      review = build(:review, body: nil)
      expect(review).not_to be_valid
    end

    it "評価がない場合は無効" do
      review = build(:review, rating: nil)
      expect(review).not_to be_valid
    end

    it "評価が1未満の場合は無効" do
      review = build(:review, rating: 0)
      expect(review).not_to be_valid
    end

    it "評価が5を超える場合は無効" do
      review = build(:review, rating: 6)
      expect(review).not_to be_valid
    end

    it "評価が1〜5の場合は有効" do
      (1..5).each do |rating|
        review = build(:review, rating: rating)
        expect(review).to be_valid
      end
    end
  end

  describe "スコープ" do
    describe ".highly_rated" do
      it "星4以上だけを評価の高い順に返す" do
        four = create(:review, rating: 4)
        five = create(:review, rating: 5)
        create(:review, rating: 3)
        expect(Review.highly_rated).to eq [ five, four ]
      end
    end

    describe ".by_users" do
      it "指定したユーザーの投稿だけを新しい順に返す" do
        author = create(:user)
        old = create(:review, user: author, created_at: 2.days.ago)
        recent = create(:review, user: author, created_at: 1.day.ago)
        create(:review)
        expect(Review.by_users(User.where(id: author.id))).to eq [ recent, old ]
      end
    end

    describe ".same_genre_as" do
      let(:ramen) { create(:genre, name: "ラーメン") }

      it "同じジャンルの他のレビューだけを新しい順に返す（自分自身は含まない）" do
        target = create(:review, genre: ramen)
        old = create(:review, genre: ramen, created_at: 2.days.ago)
        recent = create(:review, genre: ramen, created_at: 1.day.ago)
        create(:review, genre: create(:genre, name: "カフェ"))
        expect(Review.same_genre_as(target)).to eq [ recent, old ]
      end

      it "ジャンルがないレビューなら空を返す" do
        create(:review)
        expect(Review.same_genre_as(create(:review))).to be_empty
      end
    end
  end
end
