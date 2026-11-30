Rails.application.routes.draw do
  root "home#show"

  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]
  resources :quizzes, only: :index
end
