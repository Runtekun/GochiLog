import { Controller } from "@hotwired/stimulus"

// プロフィール画像を選んだら、保存する前にその場で表示する
export default class extends Controller {
  static targets = ["input", "image", "initial"]

  preview() {
    const file = this.inputTarget.files[0]
    if (!file || !file.type.startsWith("image/")) return

    if (this.objectUrl) URL.revokeObjectURL(this.objectUrl)
    this.objectUrl = URL.createObjectURL(file)
    this.imageTarget.src = this.objectUrl
    this.imageTarget.classList.remove("hidden")
    if (this.hasInitialTarget) this.initialTarget.classList.add("hidden")
  }

  disconnect() {
    if (this.objectUrl) URL.revokeObjectURL(this.objectUrl)
  }
}
