Rails.application.routes.draw do
  root "home#show"

  get "ui-kit", to: "ui_kit#show", as: :ui_kit

  resource :registration, only: %i[new create]
  resource :session, only: %i[new create destroy]
  resources :quizzes, only: %i[index new create show] do
    get :questions_csv_example, on: :collection
    resources :rooms, only: :create
  end
  resources :rooms, only: :show do
    get :players, on: :member
    delete "players/:player_id", to: "rooms#remove_player", on: :member, as: :remove_player
    post :advance, on: :member
    post :stop, on: :member
  end
  resources :game_reports, only: %i[index show], path: "game-history"

  get "join", to: "player_rooms#new", as: :join_room
  post "join", to: "player_rooms#create"
  get "play/:room_id", to: "player_rooms#show", as: :play_room
  get "play/:room_id/status", to: "player_rooms#status", as: :play_room_status
  patch "play/:room_id/readiness", to: "player_rooms#readiness", as: :play_room_readiness
  post "play/:room_id/hint", to: "player_rooms#hint", as: :play_room_hint
  post "play/:room_id/answers", to: "player_rooms#answer", as: :play_room_answers
end
