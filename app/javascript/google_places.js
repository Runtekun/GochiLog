// Google マップの JavaScript を必要になったときに1回だけ読み込み、お店の写真を取ってくる。
//
// Google の規約で、お店の写真はサーバーに保存できないので、
// ページを開いたときにブラウザから Google に直接取りに行く。
// 同じページで同じお店が何度出てきても、問い合わせは1回にする（ページを離れたら忘れる）。

let mapsReady = null
const photoRequests = new Map()

function waitFor(check, timeoutMs = 10000) {
  return new Promise((resolve, reject) => {
    const started = Date.now()
    const tick = () => {
      if (check()) return resolve()
      if (Date.now() - started > timeoutMs) return reject(new Error("Google Maps の読み込みがタイムアウトしました"))
      setTimeout(tick, 100)
    }
    tick()
  })
}

function loadGoogleMaps() {
  if (window.google?.maps?.importLibrary) return Promise.resolve()
  if (mapsReady) return mapsReady

  // マップや詳細ページは自分で読み込んでいるので、その読み込みが終わるのを待つ
  const existing = document.querySelector('script[src*="maps.googleapis.com/maps/api/js"]')
  if (existing) {
    mapsReady = waitFor(() => window.google?.maps?.importLibrary)
    return mapsReady
  }

  const key = document.querySelector('meta[name="google-maps-api-key"]')?.content
  if (!key) return Promise.reject(new Error("Google Maps の API キーがありません"))

  mapsReady = new Promise((resolve, reject) => {
    window.__gochilogMapsLoaded = () => resolve()
    const script = document.createElement("script")
    script.src = `https://maps.googleapis.com/maps/api/js?key=${encodeURIComponent(key)}&loading=async&callback=__gochilogMapsLoaded`
    script.async = true
    script.onerror = () => {
      mapsReady = null
      reject(new Error("Google Maps を読み込めませんでした"))
    }
    document.head.appendChild(script)
  })
  return mapsReady
}

// お店の写真の一覧（Place Photo の配列）を返す。取れなければ空の配列
export function fetchPlacePhotos(placeId) {
  if (!photoRequests.has(placeId)) {
    const request = (async () => {
      await loadGoogleMaps()
      const { Place } = await google.maps.importLibrary("places")
      const place = new Place({ id: placeId })
      await place.fetchFields({ fields: ["photos"] })
      return place.photos || []
    })().catch((error) => {
      photoRequests.delete(placeId) // 失敗したら次のページでまた試せるように
      console.warn(error)
      return []
    })
    photoRequests.set(placeId, request)
  }
  return photoRequests.get(placeId)
}

// 写真の撮影者（規約で、写真と一緒に表示する必要がある）
export function photoCredit(photo) {
  const author = photo.authorAttributions?.[0]
  if (!author) return null
  const uri = typeof author.uri === "string" && author.uri.startsWith("https://") ? author.uri : null
  return { name: author.displayName || "Google ユーザー", uri }
}
