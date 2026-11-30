import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["questions", "questionTemplate", "question"]

  addQuestion() {
    const question = this.appendFields(this.questionsTarget, this.questionTemplateTarget, "NEW_QUESTION")
    this.refreshQuestions()
    question.querySelector("[data-quiz-question-text]").focus()
  }

  removeQuestion(event) {
    if (this.questionTargets.length <= 1) return

    const question = this.questionFor(event)
    const next = question.nextElementSibling || question.previousElementSibling
    question.remove()
    this.refreshQuestions()
    next.querySelector("[data-quiz-question-text]").focus()
  }

  addOption(event) {
    const question = this.questionFor(event)
    const list = question.querySelector("[data-quiz-options]")
    const template = question.querySelector("[data-quiz-option-template]")
    const option = this.appendFields(list, template, "NEW_OPTION")
    this.refreshOptions(list)
    option.querySelector('input[type="text"]').focus()
  }

  removeOption(event) {
    const option = event.currentTarget.closest("[data-quiz-option]")
    const list = option.parentElement
    if (list.children.length <= 2) return

    const next = option.nextElementSibling || option.previousElementSibling
    option.remove()
    this.refreshOptions(list)
    next.querySelector('input[type="text"]').focus()
  }

  questionFor(event) {
    return event.currentTarget.closest('[data-quiz-editor-target="question"]')
  }

  appendFields(list, template, token) {
    const index = Number(list.dataset.nextIndex)
    list.dataset.nextIndex = index + 1
    list.insertAdjacentHTML("beforeend", template.innerHTML.replaceAll(token, String(index)))
    return list.lastElementChild
  }

  refreshQuestions() {
    const questions = this.questionTargets
    questions.forEach((question, index) => {
      const number = index + 1
      question.querySelector("[data-quiz-question-heading]").textContent = `Вопрос ${number}`
      const remove = question.querySelector("[data-quiz-remove-question]")
      remove.disabled = questions.length <= 1
      remove.setAttribute("aria-label", `Удалить вопрос ${number}`)
    })
  }

  refreshOptions(list) {
    const options = Array.from(list.children)
    options.forEach((option, index) => {
      const number = index + 1
      option.querySelector('input[type="radio"]').setAttribute("aria-label", `Вариант ${number} правильный`)
      option.querySelector('input[type="text"]').setAttribute("aria-label", `Текст варианта ${number}`)
      const remove = option.querySelector("button")
      remove.disabled = options.length <= 2
      remove.setAttribute("aria-label", `Удалить вариант ${number}`)
    })
  }
}
