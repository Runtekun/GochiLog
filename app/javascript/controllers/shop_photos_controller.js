import { Controller } from "@hotwired/stimulus"
import { fetchPlacePhotos, photoCredit } from "../google_places"

// 詳細ページの「お店の写真」スライド（Google の写真を最大5枚）。
// 写真1枚ごとに料金がかかるので、見ている写真だけ読み込み、めくったときに次を取りに行く。
export default class extends Controller {
  static targets = ["track", "slideTemplate", "dots", "counter", "total", "prev", "next"]
  static values = { placeId: String, max: { type: Number, default: 5 }, maxWidth: { type: Number, default: 1200 } }

  connect() {
    this.index = 0
    this.observer = new IntersectionObserver((entries) => {
      if (entries.some((entry) => entry.isIntersecting)) {
        this.observer.disconnect()
        this.load()
      }
    }, { rootMargin: "300px" })
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
  }

  async load() {
    this.photos = (await fetchPlacePhotos(this.placeIdValue)).slice(0, this.maxValue)
    if (this.photos.length === 0) return // 写真がなければ欄ごと出さない

    this.slides = this.photos.map((photo, i) => this.buildSlide(photo, i))
    this.trackTarget.replaceChildren(...this.slides)
    this.dotButtons = this.photos.map((_, i) => this.buildDot(i))
    this.dotsTarget.replaceChildren(...this.dotButtons)
    this.totalTarget.textContent = this.photos.length
    this.element.hidden = false
    this.update(0)
  }

  buildSlide(photo, i) {
    const slide = this.slideTemplateTarget.content.firstElementChild.cloneNode(true)
    slide.setAttribute("aria-label", `${this.photos.length}枚中${i + 1}枚目`)
    const credit = photoCredit(photo)
    const link = slide.querySelector("[data-role=credit]")
    if (credit) {
      link.textContent = credit.name
      if (credit.uri) link.href = credit.uri
    } else {
      slide.querySelector("figcaption").remove()
    }
    return slide
  }

  buildDot(i) {
    const dot = document.createElement("button")
    dot.type = "button"
    dot.className = "w-2.5 h-2.5 rounded-full bg-stone-300 aria-[current=true]:bg-stone-800 transition"
    dot.setAttribute("aria-label", `${i + 1}枚目の写真を見る`)
    dot.addEventListener("click", () => this.goTo(i))
    return dot
  }

  // 見ている写真を読み込む（まだなら）
  loadImage(i) {
    const img = this.slides[i]?.querySelector("img")
    if (img && !img.getAttribute("src")) img.src = this.photos[i].getURI({ maxWidth: this.maxWidthValue })
  }

  update(i) {
    this.index = i
    this.loadImage(i)
    this.counterTarget.textContent = i + 1
    this.dotButtons.forEach((dot, n) => dot.setAttribute("aria-current", n === i ? "true" : "false"))
    this.prevTarget.disabled = i === 0
    this.nextTarget.disabled = i === this.photos.length - 1
  }

  goTo(i) {
    if (!this.photos || i < 0 || i >= this.photos.length) return
    const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.trackTarget.scrollTo({ left: i * this.trackTarget.clientWidth, behavior: reduce ? "auto" : "smooth" })
    this.update(i)
  }

  prev() { this.goTo(this.index - 1) }
  next() { this.goTo(this.index + 1) }

  // 指でめくったとき
  onScroll() {
    if (!this.photos) return
    clearTimeout(this.scrollTimer)
    this.scrollTimer = setTimeout(() => {
      const i = Math.round(this.trackTarget.scrollLeft / this.trackTarget.clientWidth)
      if (i !== this.index) this.update(Math.min(Math.max(i, 0), this.photos.length - 1))
    }, 80)
  }

  onKeydown(event) {
    if (event.key === "ArrowLeft") { event.preventDefault(); this.prev() }
    if (event.key === "ArrowRight") { event.preventDefault(); this.next() }
  }
}
