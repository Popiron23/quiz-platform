require "test_helper"
require "action_cable/test_helper"
require "turbo/broadcastable/test_helper"

class RoomGameUpdatesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @room = quizzes(:geography).rooms.create!
    host = users(:host)
    post session_path, params: { email_address: host.email_address, password: "TestHost2026" }
    assert_redirected_to quizzes_path
  end

  test "game screens subscribe to the same room and reload their own frames" do
    get room_path(@room)
    assert_dom "turbo-frame#host_game[data-game-room='#{@room.id}']"
    assert_game_subscription(self)

    player = join_player("Лера")
    player.follow_redirect!
    player.assert_dom "turbo-frame#player_game[data-game-room='#{@room.id}']"
    assert_game_subscription(player)
  end

  test "starting rounds and finishing signal a reload only for the current room" do
    other_room = quizzes(:geography).rooms.create!
    @room.players.create!(name: "Лера", ready: true)
    travel_to Time.utc(2026, 11, 30, 12)

    assert_no_turbo_stream_broadcasts [other_room, :game] do
      assert_game_reload { post advance_room_path(@room) }
    end
    first_round = @room.current_round

    assert_turbo_stream_broadcasts [@room, :game], count: 0 do
      post advance_room_path(@room), params: { round_id: first_round.id }
      assert_redirected_to room_path(@room)
    end

    travel_to first_round.ends_at
    assert_game_reload { post advance_room_path(@room), params: { round_id: first_round.id } }

    final_round = @room.current_round
    travel_to final_round.ends_at
    assert_game_reload { post advance_room_path(@room), params: { round_id: final_round.id } }
    assert @room.reload.finished?
  end

  test "stopping before the deadline broadcasts once and reloading shows the final ranking" do
    @room.players.create!(name: "Лера", ready: true)
    travel_to Time.utc(2026, 11, 30, 12)
    post advance_room_path(@room)
    assert_redirected_to room_path(@room)
    assert_operator @room.current_round.ends_at, :>, Time.current

    assert_game_reload { post stop_room_path(@room) }
    get room_path(@room), headers: { "Turbo-Frame" => "host_game" }
    assert_dom "#host_game h2", "Итоговый рейтинг"
    assert_not_dom "#host_game form[action='#{stop_room_path(@room)}']"

    assert_turbo_stream_broadcasts [@room, :game], count: 0 do
      post stop_room_path(@room)
      assert_redirected_to room_path(@room)
    end
  end

  test "only the last answer broadcasts the early round closure" do
    first_player = join_player("Лера")
    last_player = join_player("Даня")
    travel_to Time.utc(2026, 11, 30, 12)
    post advance_room_path(@room)
    round = @room.current_round
    answer_path = play_room_answers_path(room_id: @room.id)
    status_path = play_room_status_path(room_id: @room.id)

    travel_to round.started_at + 5.seconds
    assert_turbo_stream_broadcasts [@room, :game], count: 0 do
      first_player.post answer_path, params: { answer: { round_id: round.id, answer_option_id: round.correct_option_id } }
    end
    assert_nil round.reload.closed_at
    first_player.get status_path
    assert_equal({ "finished" => false, "round_id" => round.id, "round_open" => true }, first_player.response.parsed_body)

    travel_to round.started_at + 10.seconds
    assert_turbo_stream_broadcasts [@room, :game], count: 1 do
      last_player.post answer_path, params: { answer: { round_id: round.id, answer_option_id: answer_options(:stockholm).id } }
    end
    assert_equal Time.current, round.reload.closed_at
    assert_operator Time.current, :<, round.ends_at
    first_player.get status_path
    assert_equal({ "finished" => false, "round_id" => round.id, "round_open" => false }, first_player.response.parsed_body)
  end

  private

  def join_player(name)
    open_session do |player|
      player.post join_room_path, params: { entry: { code: @room.code, name: } }
      player.assert_redirected_to play_room_path(room_id: @room.id)
      player.patch play_room_readiness_path(room_id: @room.id), params: { ready: "1" }
      player.assert_redirected_to play_room_path(room_id: @room.id)
    end
  end

  def assert_game_subscription(browser)
    browser.assert_dom "section > turbo-cable-stream-source", count: 1 do |sources|
      stream = Turbo::StreamsChannel.verified_stream_name(sources.first["signed-stream-name"])
      assert_equal stream_name_from([@room, :game]), stream
    end
  end

  def assert_game_reload(&action)
    streams = capture_turbo_stream_broadcasts([@room, :game], &action)
    assert_redirected_to room_path(@room)
    assert_equal 1, streams.size
    assert_equal "reload_frame", streams.first["action"]
    assert_equal "turbo-frame[data-game-room='#{@room.id}']", streams.first["targets"]
  end
end
