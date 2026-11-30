Rails.application.routes.draw do
  root "home#show"

  get "ui-kit", to: "ui_kit#show", as: :ui_kit

  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]
  resources :quizzes, only: %i[index new create show] do
    resources :rooms, only: :create
  end
  resources :rooms, only: :show

  get "join", to: "player_rooms#new", as: :join_room
  post "join", to: "player_rooms#create"
  get "play/:room_id", to: "player_rooms#show", as: :play_room
end
