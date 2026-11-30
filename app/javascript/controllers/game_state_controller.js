import { Controller } from "@hotwired/stimulus"
import { reloadFrame } from "controllers/live_frame_controller"

export default class extends Controller {
  static targets = ["clock", "progress"]
  static values = { remaining: Number, pollDelay: Number, roundId: Number, statusUrl: String }

  connect() {
    this.frame = this.element.closest("turbo-frame")
    this.stream = this.frame?.parentElement.querySelector(":scope > turbo-cable-stream-source")

    if (this.hasRemainingValue) {
      this.deadline = performance.now() + this.remainingValue
      this.clockInterval = setInterval(() => this.updateClock(), 200)
      this.updateClock()
    }

    this.pollInterval = setInterval(() => this.pollGame(), this.pollDelayValue || 1500)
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
  }

  pollGame() {
    if (this.hasRemainingValue && performance.now() >= this.deadline) {
      this.refreshFrame()
    } else if (!this.stream?.hasAttribute("connected")) {
      if (this.statusUrlValue) this.checkRoomStatus()
      else this.refreshFrame()
    }
  }

  async checkRoomStatus() {
    if (this.statusRequest) return

    const request = new AbortController()
    this.statusRequest = request
    try {
      const response = await fetch(this.statusUrlValue, { signal: request.signal })
      if (!response.ok || response.redirected) return

      const { round_id: roundId, round_open: roundOpen } = await response.json()
      if ((!roundOpen || roundId !== this.roundIdValue) && !request.signal.aborted) this.refreshFrame()
    } catch {
      // A failed status request can be retried on the next poll.
    } finally {
      this.statusRequest = null
    }
  }

  refreshFrame() {
    if (this.frame && !this.frame.hasAttribute("busy")) reloadFrame(this.frame)
  }
}
