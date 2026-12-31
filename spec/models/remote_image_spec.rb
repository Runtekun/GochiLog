require 'rails_helper'

RSpec.describe RemoteImage do
  let(:fetcher) { described_class.new }
  let(:google_photo_url) { "https://maps.googleapis.com/maps/api/place/js/PhotoService.GetPhoto?1s=abc" }

  def ok_response(content_type)
    Net::HTTPOK.new("1.1", "200", "OK").tap { |response| response["content-type"] = content_type }
  end

  def redirect_to_url(location)
    Net::HTTPFound.new("1.1", "302", "Found").tap { |response| response["location"] = location }
  end

  describe "取りに行かないURL" do
    [
      "/etc/passwd",
      "| ls",
      "file:///etc/passwd",
      "http://maps.googleapis.com/photo.jpg",
      "https://169.254.169.254/latest/meta-data/",
      "https://localhost/photo.jpg",
      "https://example.com/photo.jpg",
      "https://maps.googleapis.com.evil.example/photo.jpg",
      "https://evil.example/lh3.googleusercontent.com/photo.jpg",
      "https://user:pass@maps.googleapis.com/photo.jpg",
      "https://maps.googleapis.com:8443/photo.jpg"
    ].each do |url|
      it "#{url} は通信せずに nil を返す" do
        expect(fetcher).not_to receive(:get)
        expect(fetcher.fetch(url)).to be_nil
      end
    end

    it "文字列でなければ nil を返す" do
      expect(fetcher.fetch(nil)).to be_nil
    end
  end

  describe "取りに行くURL" do
    it "Google マップの写真は画像として取り込む" do
      allow(fetcher).to receive(:get).and_return([ ok_response("image/jpeg"), "JPEGDATA" ])
      image = fetcher.fetch(google_photo_url)
      expect(image.io.read).to eq "JPEGDATA"
      expect(image.content_type).to eq "image/jpeg"
      expect(image.filename).to eq "remote_image.jpg"
    end

    it "Google アカウントのアイコン（googleusercontent.com）も取り込む" do
      allow(fetcher).to receive(:get).and_return([ ok_response("image/png"), "PNGDATA" ])
      expect(fetcher.fetch("https://lh3.googleusercontent.com/a/abc=s96-c")&.content_type).to eq "image/png"
    end

    it "画像でない中身なら nil を返す" do
      allow(fetcher).to receive(:get).and_return([ ok_response("text/html"), "<html>" ])
      expect(fetcher.fetch(google_photo_url)).to be_nil
    end

    it "通信に失敗したら nil を返す" do
      allow(fetcher).to receive(:get).and_raise(Net::OpenTimeout)
      expect(fetcher.fetch(google_photo_url)).to be_nil
    end
  end

  describe "転送" do
    it "許可したアドレスへの転送はたどる" do
      allow(fetcher).to receive(:get).and_return(
        [ redirect_to_url("https://lh3.googleusercontent.com/p/abc"), nil ],
        [ ok_response("image/jpeg"), "JPEGDATA" ]
      )
      expect(fetcher.fetch(google_photo_url)&.io&.read).to eq "JPEGDATA"
    end

    it "許可していないアドレスへの転送はたどらない" do
      allow(fetcher).to receive(:get).and_return([ redirect_to_url("https://169.254.169.254/latest/meta-data/"), nil ])
      expect(fetcher.fetch(google_photo_url)).to be_nil
      expect(fetcher).to have_received(:get).once
    end

    it "転送が続きすぎたらやめる" do
      allow(fetcher).to receive(:get).and_return([ redirect_to_url(google_photo_url), nil ])
      expect(fetcher.fetch(google_photo_url)).to be_nil
      expect(fetcher).to have_received(:get).exactly(RemoteImage::MAX_REDIRECTS + 1).times
    end
  end
end
