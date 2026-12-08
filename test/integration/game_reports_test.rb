require "test_helper"

class GameReportsTest < ActionDispatch::IntegrationTest
  setup do
    @quiz = quizzes(:geography)
    @started_at = Time.utc(2026, 12, 1, 9)
    sign_in(self, users(:host))
  end

  test "the history lists the host's finished games newest first" do
    completed = @quiz.rooms.create!
    completed.players.create!(name: "Лера", ready: true)
    first_round = completed.start_next_round!(at: @started_at)
    final_round = completed.start_next_round!(at: first_round.ends_at)
    completed.finish!(at: final_round.ends_at)

    stopped = @quiz.rooms.create!
    stopped.join!(name: "Лера")
    travel_to @started_at + 1.hour do
      stopped.stop!
    end

    @quiz.rooms.create!
    playing = @quiz.rooms.create!
    playing.players.create!(name: "Даня", ready: true)
    playing.start_next_round!(at: @started_at)

    get quizzes_path
    assert_dom "a[href='#{game_reports_path}']", "История игр"
    get game_reports_path
    assert_response :success
    assert_dom ".game-history-entry a", count: 2 do |links|
      assert_equal [game_report_path(stopped), game_report_path(completed)], links.map { |link| link["href"] }
    end
    assert_dom ".game-history-entry:first-child h2", @quiz.title
    assert_dom ".game-history-entry:first-child time", "01.12.2026, 13:00 МСК"
    assert_dom ".game-history-entry:first-child span", "Игроков: 1"
  end

  test "a stopped game reports scores and correct, incorrect and skipped answers for the opened round" do
    room = @quiz.rooms.create!
    correct_player, incorrect_player = %w[Лера Даня Саша].map { |name| room.players.create!(name:, ready: true) }

    round = room.start_next_round!(at: @started_at)
    round.submit_answer!(player: correct_player, answer_option: answer_options(:helsinki), received_at: @started_at + 5.seconds)
    round.submit_answer!(player: incorrect_player, answer_option: answer_options(:stockholm), received_at: @started_at + 10.seconds)

    travel_to @started_at + 11.seconds do
      post stop_room_path(room)
      assert_redirected_to room_path(room)
      follow_redirect!
      assert_dom "a[href='#{game_report_path(room)}'][data-turbo-frame='_top']", "Отчёт об игре"
    end

    get game_report_path(room)
    assert_response :success
    assert_dom "h1", @quiz.title
    assert_dom "#game-ranking-title", "Итоговый рейтинг"
    assert_dom "table:not(.game-report-stats) tbody tr", count: 3 do |rows|
      ranking = rows.map { |row| row.css("td, th").map { |cell| cell.text.strip } }
      assert_equal [["1", "Лера", "875"], ["2", "Даня", "0"], ["2", "Саша", "0"]], ranking
    end
    assert_dom ".game-report-stats tbody tr", count: 1
    assert_dom ".game-report-stats tbody th", "1. #{questions(:finland).text}"
    assert_dom ".game-report-stats tbody td", count: 3 do |cells|
      assert_equal %w[1 1 1], cells.map(&:text)
    end
  end

  test "reports require the owner and a finished game" do
    room = @quiz.rooms.create!
    get game_report_path(room)
    assert_response :not_found
    room.stop!

    get game_report_path(room)
    assert_response :success
    assert_dom "#question-statistics-title + p", "Игра завершилась до первого вопроса."

    other_host = open_session
    sign_in(other_host, users(:other_host))
    other_host.get game_reports_path
    other_host.assert_dom ".quiz-empty p", "Завершённые игры появятся здесь."
    other_host.get game_report_path(room)
    other_host.assert_response :not_found

    guest = open_session
    guest.get game_report_path(room)
    guest.assert_redirected_to new_session_path
  end

  private

  def sign_in(browser, user)
    browser.post session_path, params: { email_address: user.email_address, password: "TestHost2026" }
    browser.assert_redirected_to quizzes_path
  end
end
