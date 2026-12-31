import { Controller } from "@hotwired/stimulus"

// 入力欄の文字数を「N / 上限」で表示する
export default class extends Controller {
  static targets = ["input", "count"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  update() {
    const length = this.inputTarget.value.length
    this.countTarget.textContent = `${length} / ${this.maxValue}`
    this.countTarget.classList.toggle("text-red-600", length > this.maxValue)
  }
}
