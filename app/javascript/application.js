import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import UiKitController from "controllers/ui_kit_controller"

const application = Application.start()
application.register("ui-kit", UiKitController)
