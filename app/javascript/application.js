import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import GameStateController from "controllers/game_state_controller"
import LiveFrameController from "controllers/live_frame_controller"
import QuizEditorController from "controllers/quiz_editor_controller"
import UiKitController from "controllers/ui_kit_controller"

const application = Application.start()
application.register("game-state", GameStateController)
application.register("live-frame", LiveFrameController)
application.register("quiz-editor", QuizEditorController)
application.register("ui-kit", UiKitController)
