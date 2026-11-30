Rails.application.routes.draw do
  root "home#show"

  get "ui-kit", to: "ui_kit#show", as: :ui_kit

  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]
  resources :quizzes, only: %i[index new create show]
end
