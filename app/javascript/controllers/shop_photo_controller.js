import { Controller } from "@hotwired/stimulus"
import { fetchPlacePhotos, photoCredit } from "../google_places"

// カードなどで、お店の写真（Google）を1枚出す。
// 画面に入ってきたときに初めて取りに行き、取れなければ元の画像（投稿者の写真か仮の画像）のまま見せる。
export default class extends Controller {
  static targets = ["image", "credit"]
  static values = { placeId: String, maxWidth: { type: Number, default: 640 } }

  connect() {
    this.observer = new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) {
        this.observer.disconnect()
        this.load()
      }
    }, { rootMargin: "200px" })
    this.observer.observe(this.element)
    // Google の写真が遅いときは、元の画像を先に見せる
    this.fallbackTimer = setTimeout(() => this.reveal(), 4000)
  }

  disconnect() {
    this.observer?.disconnect()
    clearTimeout(this.fallbackTimer)
  }

  async load() {
    const [photo] = await fetchPlacePhotos(this.placeIdValue)
    if (!photo || !this.hasImageTarget) return this.reveal()

    const img = this.imageTarget
    const fallbackSrc = img.src
    const cleanup = () => {
      img.removeEventListener("load", onLoad)
      img.removeEventListener("error", onError)
    }
    const onLoad = () => {
      cleanup()
      this.reveal()
      this.showCredit(photo)
    }
    const onError = () => {
      cleanup()
      img.src = fallbackSrc
      this.reveal()
    }
    img.addEventListener("load", onLoad)
    img.addEventListener("error", onError)
    img.src = photo.getURI({ maxWidth: this.maxWidthValue })
  }

  reveal() {
    clearTimeout(this.fallbackTimer)
    if (this.hasImageTarget) this.imageTarget.classList.remove("opacity-0")
  }

  showCredit(photo) {
    const credit = photoCredit(photo)
    if (!credit || !this.hasCreditTarget) return
    const el = this.creditTarget
    el.textContent = `写真: ${credit.name}`
    if (credit.uri && el.tagName === "A") el.href = credit.uri
    el.classList.remove("hidden")
  }
}
