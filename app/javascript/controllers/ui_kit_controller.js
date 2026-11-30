import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = { roomCode: String }

  static targets = [
    "hostTab", "hostPanel", "playerTab", "playerPanel", "copyNotice",
    "quizTitle", "quizForm", "editorOptions", "optionTemplate", "quizNotice",
    "joinCode", "joinName", "joinError", "playerName", "answerSubmit", "answerResult", "answerPoints"
  ]

  selectHost(event) {
    this.showPhase(this.hostTabTargets, this.hostPanelTargets, event.params.phase)
  }

  selectPlayer(event) {
    this.showPhase(this.playerTabTargets, this.playerPanelTargets, event.params.phase)
  }

  openRoom() {
    this.showPhase(this.hostTabTargets, this.hostPanelTargets, "lobby")
  }

  startRound() {
    this.showPhase(this.hostTabTargets, this.hostPanelTargets, "round")?.focus()
  }

  finishGame() {
    this.showPhase(this.hostTabTargets, this.hostPanelTargets, "final")?.focus()
  }

  async copyCode() {
    try {
      await navigator.clipboard.writeText(this.roomCodeValue)
      this.copyNoticeTarget.textContent = "Код скопирован."
    } catch {
      this.copyNoticeTarget.textContent = `Код для ручного копирования — ${this.roomCodeValue}.`
    }
  }

  newQuiz() {
    this.quizFormTarget.reset()
    this.editorOptionsTarget.querySelectorAll("[data-added-option]").forEach((option) => option.remove())
    this.quizFormTarget.querySelectorAll('input[type="text"]').forEach((input) => { input.value = "" })
    this.quizNoticeTarget.textContent = ""
  }

  addOption() {
    const index = this.editorOptionsTarget.children.length
    const option = this.optionTemplateTarget.content.cloneNode(true)
    const correct = option.querySelector('input[type="radio"]')
    const label = option.querySelector('input[type="text"]')

    correct.value = String(index)
    correct.setAttribute("aria-label", `Вариант ${index + 1} правильный`)
    label.setAttribute("aria-label", `Текст варианта ${index + 1}`)
    this.editorOptionsTarget.append(option)
    label.focus()
  }

  saveQuiz(event) {
    event.preventDefault()
    const title = event.currentTarget.elements.title.value.trim()
    if (title) this.quizTitleTargets.forEach((heading) => { heading.textContent = title })
    this.quizNoticeTarget.textContent = "Изменения применены в макете."
  }

  joinRoom(event) {
    event.preventDefault()

    if (this.joinCodeTarget.value !== this.roomCodeValue) {
      this.joinCodeTarget.setAttribute("aria-invalid", "true")
      this.joinErrorTarget.hidden = false
      this.joinErrorTarget.textContent = "Комната с таким кодом не найдена."
      this.joinCodeTarget.focus()
      return
    }

    this.clearJoinError()
    this.playerNameTarget.textContent = this.joinNameTarget.value.trim() || "Игрок"
    this.showPhase(this.playerTabTargets, this.playerPanelTargets, "lobby")?.focus()
  }

  clearJoinError() {
    this.joinCodeTarget.removeAttribute("aria-invalid")
    this.joinErrorTarget.hidden = true
    this.joinErrorTarget.textContent = ""
  }

  enableAnswer() {
    this.answerSubmitTarget.disabled = false
  }

  submitAnswer(event) {
    event.preventDefault()
    const answer = event.currentTarget.querySelector('input[name="answer"]:checked')
    if (!answer) return

    const correct = answer.dataset.correct === "true"
    this.answerResultTarget.textContent = correct ? "Правильный ответ" : "Неверный ответ"
    this.answerPointsTarget.textContent = correct ? "+750" : "0"
    this.showPhase(this.playerTabTargets, this.playerPanelTargets, "waiting")?.focus()
  }

  showPhase(tabs, panels, phase) {
    tabs.forEach((tab) => {
      tab.setAttribute("aria-pressed", String(tab.dataset.uiKitPhaseParam === phase))
    })
    panels.forEach((panel) => { panel.hidden = panel.dataset.phase !== phase })
    return panels.find((panel) => !panel.hidden)
  }
}
