require "test_helper"

class QuizGameplayTest < ActionDispatch::IntegrationTest
  test "a host creates a quiz and two players reach the final ranking" do
    password = "QuizHost2026"
    post registration_path, params: { user: {
      email_address: "gameplay-host@example.test", password:, password_confirmation: password
    } }
    assert_redirected_to quizzes_path
    follow_redirect!
    assert_dom "h1", "Мои квизы"

    get new_quiz_path
    assert_response :success
    assert_dom "form[action='#{quizzes_path}'] input[name='quiz[title]']"
    assert_difference "Quiz.count", 1 do
      post quizzes_path, params: { quiz: quiz_attributes }
    end
    quiz = Quiz.find_by!(title: "Столицы Европы")
    assert_redirected_to quiz_path(quiz)
    follow_redirect!
    assert_dom "h1", "Столицы Европы"
    assert_dom "form[action='#{quiz_rooms_path(quiz)}'] button", "Открыть комнату"

    post quiz_rooms_path(quiz)
    room = quiz.rooms.sole
    assert_redirected_to room_path(room)
    follow_redirect!
    assert_dom "#host_game .kit-room-code", room.code

    lera = join_game(room, "Лера")
    danya = join_game(room, "Даня")
    get room_path(room)
    assert_dom "#host_game li span:not([aria-hidden])", "Лера"
    assert_dom "#host_game li span:not([aria-hidden])", "Даня"
    assert_dom "#host_game form[action='#{advance_room_path(room)}'] button", "Начать игру"

    travel_to Time.utc(2026, 11, 30, 12)
    post advance_room_path(room)
    assert_redirected_to room_path(room)
    first_round = room.current_round
    follow_redirect!
    assert_dom "#host_game h2", "Столица Финляндии?"
    assert_dom "#host_game progress[max='20']"

    player_frame = { "Turbo-Frame" => "player_game" }
    lera.get play_room_path(room_id: room.id), headers: player_frame
    lera.assert_response :success
    lera.assert_dom "#player_game h1", "Столица Финляндии?"
    lera.assert_dom "#player_game form[action='#{play_room_answers_path(room_id: room.id)}'] input[type='radio']", count: 2

    # Both choose correctly. The earlier answer earns a larger bonus.
    travel_to first_round.started_at + 5.seconds
    submit_answer(lera, first_round, "Хельсинки")
    lera.assert_dom "#player_game h1", "Ответ принят"
    lera.assert_not_dom "#player_game form[action='#{play_room_answers_path(room_id: room.id)}']"
    travel_to first_round.started_at + 10.seconds
    submit_answer(danya, first_round, "Хельсинки")

    travel_to first_round.ends_at
    get room_path(room), headers: { "Turbo-Frame" => "host_game" }
    assert_response :success
    assert_dom "#host_game h2", "Таблица лидеров"
    assert_dom "#host_game tbody tr:first-child th", "Лера"
    assert_dom "#host_game tbody td", "+875"
    assert_dom "#host_game tbody td", "+750"
    assert_dom "#host_game form[action='#{advance_room_path(room)}'] button", "Следующий вопрос"

    lera.get play_room_path(room_id: room.id), headers: player_frame
    lera.assert_dom "#player_game h1", "Правильный ответ"
    lera.assert_dom "#player_game p", "+875 очков"
    lera.assert_dom "#player_game p strong", "Хельсинки"

    post advance_room_path(room), params: { round_id: first_round.id }
    assert_redirected_to room_path(room)
    second_round = room.current_round
    danya.get play_room_path(room_id: room.id), headers: player_frame
    danya.assert_dom "#player_game h1", "Столица Норвегии?"
    danya.assert_dom "#player_game progress[max='10']"

    travel_to second_round.started_at + 5.seconds
    submit_answer(lera, second_round, "Стокгольм")
    submit_answer(danya, second_round, "Осло")

    travel_to second_round.ends_at
    lera.get play_room_path(room_id: room.id), headers: player_frame
    lera.assert_dom "#player_game h1", "Неверный ответ"
    lera.assert_dom "#player_game p", "0 очков"

    get room_path(room), headers: { "Turbo-Frame" => "host_game" }
    assert_dom "#host_game form[action='#{advance_room_path(room)}'] button", "Завершить игру"
    post advance_room_path(room), params: { round_id: second_round.id }
    assert_redirected_to room_path(room)
    follow_redirect!
    assert room.reload.finished?
    assert_dom "#host_game h2", "Итоговый рейтинг"

    [lera, danya].each do |player|
      player.get play_room_path(room_id: room.id), headers: player_frame
      player.assert_dom "#player_game h1", "Игра завершена"
    end

    expected_ranking = [["1", "Даня", "1\u00A0500"], ["2", "Лера", "875"]]
    [self, lera, danya].each do |browser|
      browser.assert_dom "table tbody tr", count: 2 do |rows|
        actual_ranking = rows.map { |row| row.css("td, th").map { |cell| cell.text.strip } }
        assert_equal expected_ranking, actual_ranking
      end
    end
  end

  private

  def quiz_attributes
    {
      title: "Столицы Европы",
      questions: {
        "0" => {
          text: "Столица Финляндии?", time_limit_seconds: 20, correct_option: "0",
          options: { "0" => { text: "Хельсинки" }, "1" => { text: "Копенгаген" } }
        },
        "1" => {
          text: "Столица Норвегии?", time_limit_seconds: 10, correct_option: "1",
          options: { "0" => { text: "Стокгольм" }, "1" => { text: "Осло" } }
        }
      }
    }
  end

  def join_game(room, name)
    open_session do |player|
      player.get join_room_path(code: room.code)
      player.assert_response :success
      player.assert_dom "input[name='entry[code]'][value='#{room.code}']"
      player.post join_room_path, params: { entry: { code: room.code, name: } }
      player.assert_redirected_to play_room_path(room_id: room.id)
      player.follow_redirect!
      player.assert_dom "#player_game h1", "Ожидание старта"
      player.assert_dom "#player_game strong", name
    end
  end

  def submit_answer(player, round, choice)
    option = round.question.answer_options.find_by!(text: choice)
    player.post play_room_answers_path(room_id: round.room_id), params: {
      answer: { round_id: round.id, answer_option_id: option.id }
    }
    player.assert_redirected_to play_room_path(room_id: round.room_id)
    player.follow_redirect!
    player.assert_response :success
  end
end
