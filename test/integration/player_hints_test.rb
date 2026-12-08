require "test_helper"

class PlayerHintsTest < ActionDispatch::IntegrationTest
  setup do
    @room = quizzes(:geography).rooms.create!
    post session_path, params: { email_address: users(:host).email_address, password: "TestHost2026" }
    @first = join_ready_player("Лера")
    @second = join_ready_player("Даня")
    @play_path = play_room_path(room_id: @room.id)
    @hint_path = play_room_hint_path(room_id: @room.id)
    @answer_path = play_room_answers_path(room_id: @room.id)
  end

  test "a hint hides choices for one player, persists and halves only their points" do
    questions(:finland).answer_options.create!(text: "Рим", position: 3, correct: false)
    questions(:finland).answer_options.create!(text: "Париж", position: 4, correct: false)
    questions(:norway).answer_options.create!(text: "Берлин", position: 3, correct: false)
    round = start_round

    @first.get @play_path
    @first.assert_dom "button", "Оставить два варианта"
    @first.assert_dom "input[type='radio']", count: 4
    travel_to round.started_at + 3.seconds
    assert_difference "Hint.count", 1 do
      @first.post @hint_path, params: { round_id: round.id }
    end
    hint = Hint.find_by!(round:)
    @first.follow_redirect!
    @first.assert_dom "input[type='radio']", count: 2
    @first.assert_dom "input[type='radio'][value='#{round.correct_option_id}']"
    @first.assert_dom "input[type='radio'][value='#{hint.wrong_option_id}']"
    @first.assert_not_dom "button", "Оставить два варианта"

    @second.get @play_path
    @second.assert_dom "input[type='radio']", count: 4
    assert_no_difference "Hint.count" do
      @first.post @hint_path, params: { round_id: round.id }
    end
    @first.follow_redirect!
    @first.assert_dom "input[type='radio'][value='#{hint.wrong_option_id}']"

    hidden_option = round.question.answer_options.where.not(id: [round.correct_option_id, hint.wrong_option_id]).first!
    assert_no_difference "Answer.count" do
      submit(@first, round, hidden_option.id)
    end
    @first.follow_redirect!
    @first.assert_dom "[role='alert']", /убран подсказкой/
    submit(@first, round, round.correct_option_id)
    submit(@second, round, round.correct_option_id)
    assert_equal 462, round.answers.find_by!(player: hint.player).points
    assert_equal 925, round.answers.where.not(player: hint.player).sole.points

    post advance_room_path(@room), params: { round_id: round.id }
    next_round = @room.current_round
    @first.get @play_path
    @first.assert_dom "input[type='radio']", count: 3
    @first.assert_not_dom "button", "Оставить два варианта"
    assert_no_difference "Hint.count" do
      @first.post @hint_path, params: { round_id: next_round.id }
    end
    @first.follow_redirect!
    @first.assert_dom "[role='alert']", "Ты уже использовал подсказку в этой игре."
  end

  test "hints require a supported open question and a player who has not answered" do
    round = start_round
    @first.get @play_path
    @first.assert_not_dom "button", "Оставить два варианта"
    assert_no_difference "Hint.count" do
      @first.post @hint_path, params: { round_id: round.id }
    end
    @first.follow_redirect!
    @first.assert_dom "[role='alert']", /тремя или четырьмя/

    travel_to round.ends_at
    questions(:norway).answer_options.create!(text: "Берлин", position: 3, correct: false)
    post advance_room_path(@room), params: { round_id: round.id }
    next_round = @room.current_round
    submit(@first, next_round, next_round.correct_option_id)
    assert_no_difference "Hint.count" do
      @first.post @hint_path, params: { round_id: next_round.id }
    end
    @first.follow_redirect!
    @first.assert_dom "[role='alert']", /до отправки ответа/

    travel_to next_round.ends_at
    assert_no_difference "Hint.count" do
      @second.post @hint_path, params: { round_id: next_round.id }
    end
    @second.follow_redirect!
    @second.assert_dom "[role='alert']", /до отправки ответа/
  end

  private

  def join_ready_player(name)
    open_session do |player|
      player.post join_room_path, params: { entry: { code: @room.code, name: } }
      player.assert_redirected_to play_room_path(room_id: @room.id)
      player.patch play_room_readiness_path(room_id: @room.id), params: { ready: "1" }
    end
  end

  def start_round
    travel_to Time.utc(2026, 12, 8, 9)
    post advance_room_path(@room)
    assert_redirected_to room_path(@room)
    @room.current_round
  end

  def submit(player, round, option_id)
    player.post @answer_path, params: { answer: { round_id: round.id, answer_option_id: option_id } }
  end
end
