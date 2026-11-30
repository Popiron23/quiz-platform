import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["clock", "progress"]
  static values = { url: String, remaining: Number, pollDelay: Number, statusUrl: String }

  connect() {
    if (this.hasRemainingValue) {
      this.deadline = performance.now() + this.remainingValue
      this.clockInterval = setInterval(() => this.updateClock(), 200)
      if (this.statusUrlValue) this.startPolling(() => this.checkRoomStatus())
      this.updateClock()
    } else {
      this.startPolling()
    }
  }

  disconnect() {
    clearInterval(this.clockInterval)
    clearInterval(this.pollInterval)
    this.statusRequest?.abort()
  }

  updateClock() {
    const remaining = Math.max(this.deadline - performance.now(), 0)
    const seconds = Math.ceil(remaining / 1000)
    const minutesPart = String(Math.floor(seconds / 60)).padStart(2, "0")
    const secondsPart = String(seconds % 60).padStart(2, "0")

    this.clockTarget.textContent = `${minutesPart}:${secondsPart}`
    this.progressTarget.value = remaining / 1000
    if (remaining > 0) return

    clearInterval(this.clockInterval)
    this.refreshFrame()
    this.startPolling()
  }

  startPolling(refresh = () => this.refreshFrame()) {
    clearInterval(this.pollInterval)
    this.pollInterval = setInterval(refresh, this.pollDelayValue || 1500)
  }

  async checkRoomStatus() {
    if (this.statusRequest) return

    const request = new AbortController()
    this.statusRequest = request
    try {
      const response = await fetch(this.statusUrlValue, { signal: request.signal })
      if (!response.ok || response.redirected) return

      const { finished } = await response.json()
      if (finished && !request.signal.aborted) this.refreshFrame()
    } catch {
      // A failed status request can be retried on the next poll.
    } finally {
      this.statusRequest = null
    }
  }

  refreshFrame() {
    const frame = this.element.closest("turbo-frame")
    if (!frame || frame.hasAttribute("busy")) return

    if (frame.src) frame.reload()
    else frame.src = this.urlValue
  }
}
