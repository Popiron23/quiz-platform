require "test_helper"

class RoomTest < ActiveSupport::TestCase
  setup do
    @quiz = quizzes(:geography)
    @started_at = Time.utc(2026, 11, 30, 12)
    @room = @quiz.rooms.create!
  end

  test "a six digit code is unique while a room is open and reusable after the game" do
    assert @room.lobby?
    assert_match(/\A[0-9]{6}\z/, @room.code)

    duplicate = @quiz.rooms.build(code: @room.code)
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:code, :taken)

    @room.players.create!(name: "Лера", ready: true)
    first_round = @room.start_next_round!(at: @started_at)
    assert Room.open.exists?(id: @room.id)
    assert_not duplicate.valid?

    final_round = @room.start_next_round!(at: first_round.ends_at)
    @room.finish!(at: final_round.ends_at)

    replacement = @quiz.rooms.create!(code: @room.code)
    assert_not Room.open.exists?(id: @room.id)
    assert_equal @room.code, replacement.code
    assert replacement.lobby?
  end

  test "players join in the lobby and rounds advance only at their deadlines" do
    player = @room.join!(name: " Лера ")
    assert_equal "Лера", player.name
    @room.set_player_readiness!(player.id, ready: true)

    first_round = @room.start_next_round!(at: @started_at)
    assert @room.playing?
    assert_equal questions(:finland), @room.current_round.question
    assert_equal @started_at + 20.seconds, first_round.ends_at

    assert_no_difference -> { @room.players.count } do
      error = assert_raises(ActiveRecord::RecordInvalid) { @room.join!(name: "Новый игрок") }
      assert error.record.errors.of_kind?(:room, :joining_closed)
    end
    assert_raises(Room::InvalidTransition) { @room.start_next_round!(at: first_round.ends_at - 1.second) }
    assert_raises(Room::InvalidTransition) { @room.finish!(at: first_round.ends_at) }

    final_round = @room.start_next_round!(at: first_round.ends_at)
    assert_equal questions(:norway), final_round.question
    assert_equal 2, final_round.position
    assert_equal first_round.ends_at + 10.seconds, final_round.ends_at
    assert_raises(Room::InvalidTransition) { @room.finish!(at: final_round.ends_at - 1.second) }

    @room.finish!(at: final_round.ends_at)
    assert @room.reload.finished?
  end

  test "the leaderboard sums scores across rounds and gives ties the same place" do
    leader, tied_first, tied_second, no_answer = %w[Лера Даня Саша Лена].map do |name|
      @room.players.create!(name:, ready: true)
    end
    first_round = @room.start_next_round!(at: @started_at)

    first_round.submit_answer!(player: leader, answer_option: answer_options(:helsinki), received_at: @started_at)
    [tied_first, tied_second].each do |player|
      first_round.submit_answer!(player:, answer_option: answer_options(:helsinki), received_at: @started_at + 10.seconds)
    end
    final_round = @room.start_next_round!(at: first_round.ends_at)
    final_round.submit_answer!(player: leader, answer_option: answer_options(:oslo), received_at: final_round.started_at + 5.seconds)

    expected = [[leader.id, 1750, 1], [tied_first.id, 750, 2], [tied_second.id, 750, 2], [no_answer.id, 0, 4]]
    assert_equal expected, @room.leaderboard.map { |entry| entry.values_at(:player_id, :points, :place) }
  end

  test "a played question stays available until its quiz and games are deleted together" do
    player = @room.players.create!(name: "Лера", ready: true)
    round = @room.start_next_round!(at: @started_at)
    choice = answer_options(:helsinki)
    answer = round.submit_answer!(player:, answer_option: choice, received_at: @started_at)

    assert_not round.question.destroy
    assert_not choice.destroy

    @quiz.destroy!
    assert_not Room.exists?(@room.id)
    assert_not Round.exists?(round.id)
    assert_not Answer.exists?(answer.id)
  end
end
