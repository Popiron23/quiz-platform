import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import QuizEditorController from "controllers/quiz_editor_controller"
import UiKitController from "controllers/ui_kit_controller"

const application = Application.start()
application.register("quiz-editor", QuizEditorController)
application.register("ui-kit", UiKitController)
