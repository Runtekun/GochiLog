module ReviewsHelper
  # 住所から「渋谷区」「横浜市」のような地域名だけを取り出す
  # 例: "日本、〒150-0002 東京都渋谷区渋谷2-1-1" → "渋谷区"
  def review_area(address)
    return if address.blank?

    # 都道府県のあとに続く「〇〇区」「〇〇市」「〇〇町」「〇〇村」を探す
    # （「京都府京都市」のように地名に「都」が入る場合があるので、都道府県名ごと照合する）
    match = address.match(/(?:東京都|北海道|京都府|大阪府|[^\s\d、]{2,3}県)([^\s\d、]+?[区市町村])/) ||
            address.match(/([^\s\d、]+?[区市町村])/)
    match&.captures&.first
  end
end
