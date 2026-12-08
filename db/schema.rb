# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_08_090100) do
  create_table "answer_options", force: :cascade do |t|
    t.integer "question_id", null: false
    t.text "text", null: false
    t.integer "position", null: false
    t.boolean "correct", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id", "position"], name: "index_answer_options_on_question_id_and_position", unique: true
    t.index ["question_id"], name: "index_answer_options_one_correct_per_question", unique: true, where: "correct = 1"
    t.check_constraint "position > 0", name: "answer_options_position_positive"
  end

  create_table "answers", force: :cascade do |t|
    t.integer "round_id", null: false
    t.integer "player_id", null: false
    t.integer "answer_option_id", null: false
    t.datetime "received_at", null: false
    t.integer "points", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["answer_option_id"], name: "index_answers_on_answer_option_id"
    t.index ["player_id"], name: "index_answers_on_player_id"
    t.index ["round_id", "player_id"], name: "index_answers_on_round_id_and_player_id", unique: true
    t.check_constraint "points BETWEEN 0 AND 1000", name: "answers_points_in_range"
  end

  create_table "hints", force: :cascade do |t|
    t.integer "player_id", null: false
    t.integer "round_id", null: false
    t.integer "wrong_option_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["player_id"], name: "index_hints_on_player_id", unique: true
    t.index ["round_id"], name: "index_hints_on_round_id"
    t.index ["wrong_option_id"], name: "index_hints_on_wrong_option_id"
  end

  create_table "players", force: :cascade do |t|
    t.integer "room_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "ready", default: false, null: false
    t.index ["room_id"], name: "index_players_on_room_id"
  end

  create_table "questions", force: :cascade do |t|
    t.integer "quiz_id", null: false
    t.text "text", null: false
    t.integer "position", null: false
    t.integer "time_limit_seconds", default: 20, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["quiz_id", "position"], name: "index_questions_on_quiz_id_and_position", unique: true
    t.check_constraint "position > 0", name: "questions_position_positive"
    t.check_constraint "time_limit_seconds > 0", name: "questions_time_limit_positive"
  end

  create_table "quizzes", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_quizzes_on_user_id"
  end

  create_table "rooms", force: :cascade do |t|
    t.integer "quiz_id", null: false
    t.string "code", null: false
    t.string "status", default: "lobby", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "finished_at"
    t.index ["code"], name: "index_rooms_on_open_code", unique: true, where: "status IN ('lobby', 'playing')"
    t.index ["quiz_id"], name: "index_rooms_on_quiz_id"
    t.check_constraint "length(code) = 6 AND code NOT GLOB '*[^0-9]*'", name: "rooms_code_six_digits"
    t.check_constraint "status IN ('lobby', 'playing', 'finished')", name: "rooms_valid_status"
  end

  create_table "rounds", force: :cascade do |t|
    t.integer "room_id", null: false
    t.integer "question_id", null: false
    t.integer "correct_option_id", null: false
    t.integer "position", null: false
    t.datetime "started_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "closed_at"
    t.index ["correct_option_id"], name: "index_rounds_on_correct_option_id"
    t.index ["question_id"], name: "index_rounds_on_question_id"
    t.index ["room_id", "position"], name: "index_rounds_on_room_id_and_position", unique: true
    t.index ["room_id", "question_id"], name: "index_rounds_on_room_id_and_question_id", unique: true
    t.check_constraint "ends_at > started_at", name: "rounds_end_after_start"
    t.check_constraint "position > 0", name: "rounds_position_positive"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "answer_options", "questions"
  add_foreign_key "answers", "answer_options"
  add_foreign_key "answers", "players"
  add_foreign_key "answers", "rounds"
  add_foreign_key "hints", "answer_options", column: "wrong_option_id"
  add_foreign_key "hints", "players"
  add_foreign_key "hints", "rounds"
  add_foreign_key "players", "rooms"
  add_foreign_key "questions", "quizzes"
  add_foreign_key "quizzes", "users"
  add_foreign_key "rooms", "quizzes"
  add_foreign_key "rounds", "answer_options", column: "correct_option_id"
  add_foreign_key "rounds", "questions"
  add_foreign_key "rounds", "rooms"
  add_foreign_key "sessions", "users"
end
