require "net/http"

# 外部の画像URLから、画像を安全に取り込むためのクラス
#
# 利用者が送ってきたURLを URI.open でそのまま開くと、
#   - "/etc/passwd" のようなパスはサーバー内のファイルとして読まれる
#   - "|コマンド" はコマンドとして実行されうる
#   - 内部ネットワークのアドレスへサーバーがアクセスさせられる（SSRF）
# ので、許可した Google の写真のアドレスだけを https で取りに行く。
#
#   image = RemoteImage.fetch(url)   # 取り込めなければ nil
#   record.image.attach(io: image.io, filename: image.filename, content_type: image.content_type) if image
class RemoteImage
  # Google マップの写真（Places の写真）と、Google アカウントのアイコン
  ALLOWED_HOSTS = [ "maps.googleapis.com", /\A[a-z0-9-]+\.googleusercontent\.com\z/ ].freeze
  ALLOWED_TYPES = { "image/jpeg" => "jpg", "image/png" => "png", "image/webp" => "webp", "image/gif" => "gif" }.freeze
  MAX_BYTES = 5.megabytes
  MAX_REDIRECTS = 3
  TIMEOUT_SECONDS = 5

  Result = Data.define(:io, :content_type, :filename)

  def self.fetch(url)
    new.fetch(url)
  end

  def fetch(url, redirects_left = MAX_REDIRECTS)
    uri = allowed_uri(url)
    return nil unless uri

    response, body = get(uri)
    case response
    when Net::HTTPRedirection
      # 転送先も同じ条件で確かめる
      return nil if redirects_left.zero? || response["location"].blank?
      fetch(URI.join(uri.to_s, response["location"]).to_s, redirects_left - 1)
    when Net::HTTPSuccess
      build_result(response, body)
    end
  rescue StandardError => e
    Rails.logger.warn("RemoteImage: #{e.class}: #{e.message}")
    nil
  end

  # https で、ポートが443で、許可したホストのときだけ URI を返す
  def allowed_uri(url)
    return nil unless url.is_a?(String)
    uri = URI.parse(url)
    return nil unless uri.is_a?(URI::HTTPS) && uri.port == 443 && uri.userinfo.nil?
    return nil unless ALLOWED_HOSTS.any? { |host| host === uri.host.to_s.downcase }
    uri
  rescue URI::InvalidURIError
    nil
  end

  private

  # [レスポンス, 本文] を返す。成功以外と大きすぎる画像は本文を読まない
  def get(uri)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                    open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
      http.request(Net::HTTP::Get.new(uri)) do |response|
        return [ response, nil ] unless response.is_a?(Net::HTTPSuccess)
        return [ response, nil ] if response.content_length.to_i > MAX_BYTES

        body = +""
        response.read_body do |chunk|
          body << chunk
          return [ response, nil ] if body.bytesize > MAX_BYTES
        end
        return [ response, body ]
      end
    end
  end

  def build_result(response, body)
    extension = ALLOWED_TYPES[response.content_type.to_s.downcase]
    return nil if extension.nil? || body.blank?
    Result.new(io: StringIO.new(body), content_type: response.content_type.downcase, filename: "remote_image.#{extension}")
  end
end
