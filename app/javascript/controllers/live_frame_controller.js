import { Turbo } from "@hotwired/turbo-rails"
import { Controller } from "@hotwired/stimulus"

export function reloadFrame(frame) {
  if (frame.src) frame.reload()
  else frame.src = frame.dataset.liveFrameUrl
}

Turbo.StreamActions.reload_frame = function () {
  this.targetElements.forEach(reloadFrame)
}

export default class extends Controller {
  static targets = ["source", "frame"]

  connect() {
    this.observer = new MutationObserver(() => this.reloadWhenSubscribed())
    this.observer.observe(this.sourceTarget, { attributeFilter: ["connected"] })
    this.reloadWhenSubscribed()
  }

  disconnect() {
    this.observer.disconnect()
  }

  reloadWhenSubscribed() {
    if (this.sourceTarget.hasAttribute("connected")) reloadFrame(this.frameTarget)
  }
}
