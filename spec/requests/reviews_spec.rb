require 'rails_helper'

RSpec.describe "Reviews", type: :request do
  let(:user) { create(:user) }
  let(:shop) { create(:shop) }
  let(:review) { create(:review, user: user, shop: shop) }

  describe "GET /reviews" do
    context "未ログイン" do
      it "ログインしなくても一覧が表示される" do
        review
        get reviews_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(shop.name)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "一覧が表示される" do
        get reviews_path
        expect(response).to have_http_status(:ok)
      end

      it "フォロー中の人がいれば「フォロー中の人の投稿」が表示される" do
        followed = create(:user)
        create(:relationship, follower: user, followed: followed)
        create(:review, user: followed)
        get reviews_path
        expect(response.body).to include("フォロー中の人の投稿")
      end

      it "誰もフォローしていなければ「フォロー中の人の投稿」は表示されない" do
        review
        get reviews_path
        expect(response.body).not_to include("フォロー中の人の投稿")
      end
    end

    context "棚と絞り込み" do
      let(:ramen) { create(:genre, name: "ラーメン") }
      let(:cafe) { create(:genre, name: "カフェ") }

      it "星4以上のレビューがあれば「評価が高いお店」が表示される" do
        create(:review, rating: 5)
        get reviews_path
        expect(response.body).to include("評価が高いお店")
      end

      it "星3以下しかなければ「評価が高いお店」は表示されない" do
        create(:review, rating: 3)
        get reviews_path
        expect(response.body).not_to include("評価が高いお店")
      end

      it "ジャンルで絞り込むと、そのジャンルだけが表示され棚は隠れる" do
        ramen_review = create(:review, rating: 5, genre: ramen)
        cafe_review = create(:review, rating: 5, genre: cafe)
        get reviews_path, params: { q: { genre_id_eq: ramen.id } }
        # 店名は検索候補にも出るので、カードのリンク先で判定する
        expect(response.body).to include(review_path(ramen_review))
        expect(response.body).not_to include(review_path(cafe_review))
        expect(response.body).not_to include("評価が高いお店")
        expect(response.body).to include("検索結果")
      end

      it "検索語が空なら絞り込み扱いにしない" do
        create(:review, rating: 5)
        get reviews_path, params: { q: { shop_name_or_user_name_or_genre_name_cont: "" } }
        expect(response.body).to include("評価が高いお店")
      end
    end

    context "ページネーション" do
      # 新しい順に並ぶので、最初に作った1件だけが2ページ目に回る
      let!(:oldest) { create(:review, created_at: 1.day.ago) }
      let!(:newer) { create_list(:review, 12) }

      it "13件以上あれば2ページ目へのリンクが出て、最も古い1件は1ページ目に出ない" do
        get reviews_path
        expect(response.body).to include("page=2")
        expect(response.body).not_to include(%(href="#{review_path(oldest)}"))
      end

      it "2ページ目に最も古い1件が表示される" do
        get reviews_path(page: 2)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(%(href="#{review_path(oldest)}"))
      end

      it "検索中も条件を保ったまま次のページへ進める" do
        get reviews_path, params: { q: { rating_gteq: 1 } }
        expect(response.body).to match(/href="[^"]*q%5Brating_gteq%5D=1[^"]*page=2|href="[^"]*page=2[^"]*q%5Brating_gteq%5D=1/)
      end
    end
  end

  describe "GET /reviews/:id" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        get review_path(review)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "詳細が表示される" do
        get review_path(review)
        expect(response).to have_http_status(:ok)
      end

      it "本文の改行が段落として表示される" do
        review.update!(body: "1行目\n\n2行目")
        get review_path(review)
        expect(response.body).to include("<p>1行目</p>").and include("<p>2行目</p>")
      end

      it "同じジャンルの他のレビューが「同じジャンルのお店」に表示される" do
        ramen = create(:genre, name: "ラーメン")
        review.update!(genre: ramen)
        other = create(:review, genre: ramen)
        get review_path(review)
        expect(response.body).to include("同じジャンルのお店")
        expect(response.body).to include(%(href="#{review_path(other)}"))
      end

      it "ジャンルがなければ「同じジャンルのお店」は表示されない" do
        create(:review)
        get review_path(review)
        expect(response.body).not_to include("同じジャンルのお店")
      end

      it "緯度・経度がなくても表示でき、地図とGoogleマップのリンクは出ない" do
        # バリデーション追加前の古いデータを想定（DB上は NULL を許可している）
        shop.update_columns(latitude: nil, longitude: nil)
        get review_path(review)
        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include('id="map"')
        expect(response.body).not_to include("Googleマップで開く")
      end

      it "自分の投稿なら編集・削除が出て、他人の投稿なら出ない" do
        get review_path(review)
        expect(response.body).to include(edit_review_path(review))

        others = create(:review)
        get review_path(others)
        expect(response.body).not_to include(edit_review_path(others))
      end
    end

    context "未ログインで詳細を開いてからログインした場合" do
      it "開こうとした詳細ページに戻る" do
        get review_path(review)
        post user_session_path, params: { user: { email: user.email, password: "password123" } }
        expect(response).to redirect_to(review_path(review))
      end
    end
  end

  describe "GET /reviews/new" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        get new_review_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "新規作成フォームが表示される" do
        get new_review_path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "POST /reviews" do
    let(:params) do
      { shop_name: "麺屋こがね", latitude: 35.68, longitude: 139.76, address: "東京都渋谷区",
        review: { body: "おいしかった", rating: 4 } }
    end

    before { sign_in user }

    it "候補から選んだお店（place_id あり）がもうあれば、同じお店にまとめる" do
      shop = create(:shop, place_id: "ChIJ_koga")
      expect {
        post reviews_path, params: params.merge(place_id: "ChIJ_koga")
      }.to change(Review, :count).by(1).and change(Shop, :count).by(0)
      expect(Review.last.shop).to eq shop
    end

    it "初めてのお店なら place_id つきで新しく作る" do
      expect {
        post reviews_path, params: params.merge(place_id: "ChIJ_new")
      }.to change(Shop, :count).by(1)
      expect(Review.last.shop.place_id).to eq "ChIJ_new"
    end

    it "地図で場所を決めた（place_id なし）ときは、毎回新しいお店にする" do
      create(:shop, name: "麺屋こがね")
      expect { post reviews_path, params: params }.to change(Shop, :count).by(1)
    end

    it "レビューが保存できなければ、新しいお店も作らない" do
      expect {
        post reviews_path, params: params.merge(place_id: "ChIJ_new", review: { body: "", rating: 4 })
      }.not_to change(Shop, :count)
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "お店の場所がなければ、エラーを出してどちらも作らない" do
      expect {
        post reviews_path, params: params.merge(latitude: "", longitude: "")
      }.not_to change { [ Review.count, Shop.count ] }
      expect(response.body).to include("お店の場所を、候補から選ぶか地図で指定してください")
    end

    it "Google の写真を取り込まない（shop_photo_url は受け取らない）" do
      expect(Net::HTTP).not_to receive(:start)
      post reviews_path, params: params.merge(shop_photo_url: "https://maps.googleapis.com/photo")
      expect(Review.last.image).not_to be_attached
    end
  end

  describe "GET /reviews/:id/edit" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        get edit_review_path(review)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "編集フォームが表示される" do
        get edit_review_path(review)
        expect(response).to have_http_status(:ok)
      end
    end

    context "他のユーザーのレビュー" do
      before { sign_in create(:user) }

      it "編集できずレビュー一覧にリダイレクトされる" do
        get edit_review_path(review)
        expect(response).to redirect_to(reviews_path)
      end
    end
  end

  describe "PATCH /reviews/:id" do
    context "自分のレビュー" do
      before { sign_in user }

      let(:shared_shop) { create(:shop, name: "麺屋こがね", place_id: "ChIJ_koga") }
      let(:review) { create(:review, user: user, shop: shared_shop) }
      let!(:others_review) { create(:review, shop: shared_shop) }
      let(:same_shop_params) do
        { place_id: "ChIJ_koga", shop_name: "麺屋こがね", latitude: shared_shop.latitude, longitude: shared_shop.longitude }
      end

      it "お店を変えなければ、お店はそのまま" do
        patch review_path(review), params: same_shop_params.merge(review: { body: "また行きたい" })
        expect(review.reload.body).to eq "また行きたい"
        expect(review.shop).to eq shared_shop
      end

      it "別のお店を選ぶと、レビューが指すお店だけが変わり、ほかの人のレビューのお店は変わらない" do
        patch review_path(review), params: { place_id: "ChIJ_other", shop_name: "中華そば 一灯", latitude: 35.7, longitude: 139.7,
                                             review: { body: "おいしかったです。" } }
        expect(review.reload.shop.place_id).to eq "ChIJ_other"
        expect(shared_shop.reload.name).to eq "麺屋こがね"
        expect(others_review.reload.shop).to eq shared_shop
      end

      it "どのレビューにも使われなくなったお店は消す" do
        others_review.destroy
        expect {
          patch review_path(review), params: { place_id: "ChIJ_other", shop_name: "中華そば 一灯", latitude: 35.7, longitude: 139.7,
                                               review: { body: "おいしかったです。" } }
        }.not_to change(Shop, :count)
        expect(Shop.exists?(shared_shop.id)).to be false
      end
    end

    context "他のユーザーのレビュー" do
      before { sign_in create(:user) }

      it "更新されずレビュー一覧にリダイレクトされる" do
        patch review_path(review), params: { review: { body: "書き換え" } }
        expect(response).to redirect_to(reviews_path)
        expect(review.reload.body).to eq("おいしかったです。")
      end
    end
  end

  describe "DELETE /reviews/:id" do
    context "未ログイン" do
      it "ログインページにリダイレクトされる" do
        delete review_path(review)
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "ログイン済み" do
      before { sign_in user }

      it "レビューを削除してレビュー一覧にリダイレクトされる" do
        review
        expect { delete review_path(review) }.to change(Review, :count).by(-1)
        expect(response).to redirect_to(reviews_path)
      end

      it "同じお店にほかのレビューがあれば、お店は消さない" do
        create(:review, shop: review.shop)
        expect { delete review_path(review) }.not_to change(Shop, :count)
      end

      it "最後のレビューを消したら、お店も消す" do
        review
        expect { delete review_path(review) }.to change(Shop, :count).by(-1)
      end
    end

    context "他のユーザーのレビュー" do
      before { sign_in create(:user) }

      it "削除されずレビュー一覧にリダイレクトされる" do
        review
        expect { delete review_path(review) }.not_to change(Review, :count)
        expect(response).to redirect_to(reviews_path)
      end
    end
  end
end
