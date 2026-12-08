require "test_helper"

class RoundTest < ActiveSupport::TestCase
  setup do
    @room = quizzes(:geography).rooms.create!
    @players = %w[Лера Даня Саша Лена].map { |name| @room.players.create!(name:, ready: true) }
    @started_at = Time.utc(2026, 11, 30, 12)
    @round = @room.start_next_round!(at: @started_at)
    @correct = answer_options(:helsinki)
  end

  test "a correct answer earns a higher bonus when received earlier" do
    immediate = submit(@players[0], at: @started_at)
    halfway = submit(@players[1], at: @started_at + 10.seconds)
    near_deadline = submit(@players[2], at: @round.ends_at - 0.1.seconds)
    wrong = submit(@players[3], at: @started_at, option: answer_options(:stockholm))

    assert_equal [1000, 750, 502, 0], [immediate, halfway, near_deadline, wrong].map { |answer| answer.reload.points }
    assert_equal near_deadline.received_at, @round.reload.closed_at
    assert_equal @started_at + 20.seconds, @round.ends_at
  end

  test "a round rejects answers before its start and from the deadline onward" do
    [@started_at - 1.second, @round.ends_at, @round.ends_at + 1.second].each do |time|
      assert_no_difference -> { @round.answers.count } do
        error = assert_raises(ActiveRecord::RecordInvalid) { submit(@players[0], at: time) }
        assert error.record.errors.of_kind?(:received_at, :outside_round)
      end
    end

    assert_equal 500, submit(@players[0], at: @round.ends_at - 0.001.seconds).points
  end

  test "a repeated response leaves the first answer and score intact" do
    player = @players[0]
    first_answer = submit(player, at: @started_at + 10.seconds)

    assert_no_difference -> { @round.answers.count } do
      error = assert_raises(ActiveRecord::RecordInvalid) do
        submit(player, at: @started_at + 11.seconds, option: answer_options(:stockholm))
      end
      assert error.record.errors.of_kind?(:player_id, :taken)
    end
    assert_equal @correct, first_answer.reload.answer_option
    assert_equal 750, first_answer.points
  end

  test "an answer must use a player from the room and an option from the question" do
    outsider = quizzes(:geography).rooms.create!.join!(name: "Гость другой комнаты")

    assert_no_difference -> { @round.answers.count } do
      error = assert_raises(ActiveRecord::RecordInvalid) { submit(outsider, at: @started_at) }
      assert error.record.errors.of_kind?(:player, :wrong_room)

      error = assert_raises(ActiveRecord::RecordInvalid) do
        submit(@players[0], at: @started_at, option: answer_options(:oslo))
      end
      assert error.record.errors.of_kind?(:answer_option, :wrong_question)
    end
  end

  private

  def submit(player, at:, option: @correct)
    @round.submit_answer!(player:, answer_option: option, received_at: at)
  end
end
