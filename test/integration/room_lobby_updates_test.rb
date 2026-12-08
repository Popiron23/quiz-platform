require "test_helper"
require "action_cable/test_helper"
require "turbo/broadcastable/test_helper"

class RoomLobbyUpdatesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  test "joining broadcasts a reload for the room's player list" do
    room = quizzes(:geography).rooms.create!
    other_room = quizzes(:geography).rooms.create!
    frame_id = "lobby_players_room_#{room.id}"
    sign_in(users(:host))
    get room_path(room)
    assert_response :success
    assert_dom "#host_game .game-projector > turbo-cable-stream-source", count: 1 do |sources|
      stream = Turbo::StreamsChannel.verified_stream_name(sources.first["signed-stream-name"])
      assert_equal stream_name_from([room, :lobby_players]), stream
    end
    assert_dom "turbo-frame##{frame_id} h3", "Игроки 0"

    player = open_session
    entry = { entry: { code: room.code, name: "Лера" } }
    streams = capture_turbo_stream_broadcasts [room, :lobby_players] do
      assert_no_turbo_stream_broadcasts [other_room, :lobby_players] do
        player.post join_room_path, params: entry
        player.assert_redirected_to play_room_path(room_id: room.id)
      end
    end
    assert_equal 1, streams.size
    assert_equal "reload_frame", streams.first["action"]
    assert_equal frame_id, streams.first["target"]

    get players_room_path(room), headers: { "Turbo-Frame" => frame_id }
    assert_response :success
    assert_dom "turbo-frame##{frame_id} h3", "Игроки 1"
    assert_dom "turbo-frame##{frame_id} .game-lobby-player-name span", "Лера"

    assert_turbo_stream_broadcasts [room, :lobby_players], count: 0 do
      player.post join_room_path, params: entry
      player.assert_redirected_to play_room_path(room_id: room.id)
    end
  end

  test "another host cannot load the room's player list" do
    room = quizzes(:geography).rooms.create!
    sign_in(users(:other_host))

    get players_room_path(room), headers: { "Turbo-Frame" => "lobby_players_room_#{room.id}" }
    assert_response :not_found
  end

  test "players can cancel readiness and the host can start only when everyone is ready" do
    room = quizzes(:geography).rooms.create!
    sign_in(users(:host))
    assert_no_difference "Round.count" do
      post advance_room_path(room)
    end

    first = join_player(room, "Лера")
    second = join_player(room, "Даня")
    readiness_path = play_room_readiness_path(room_id: room.id)

    assert_turbo_stream_broadcasts [room, :lobby_players], count: 1 do
      first.patch readiness_path, params: { ready: "1" }
    end
    get players_room_path(room)
    assert_dom "aside p", "Готовы 1 из 2"
    assert_dom "button[disabled]", "Начать игру"
    assert_no_difference "Round.count" do
      post advance_room_path(room)
    end

    second.patch readiness_path, params: { ready: "1" }
    get players_room_path(room)
    assert_dom "aside p", "Готовы 2 из 2"
    assert_dom "button:not([disabled])", "Начать игру"
    first.patch readiness_path, params: { ready: "0" }
    assert_not room.reload.ready_to_start?
    first.patch readiness_path, params: { ready: "1" }

    assert_difference "Round.count", 1 do
      post advance_room_path(room)
    end
    first.patch readiness_path, params: { ready: "0" }
    delete remove_player_room_path(room, room.players.find_by!(name: "Даня"))
    assert_equal 2, room.players.where(ready: true).count
  end

  test "removing a lobby player updates the roster and sends that player back to join" do
    room = quizzes(:geography).rooms.create!
    removed_browser = join_player(room, "Лера")
    join_player(room, "Даня")
    removed = room.players.find_by!(name: "Лера")
    sign_in(users(:other_host))
    delete remove_player_room_path(room, removed)
    assert_response :not_found
    assert Player.exists?(removed.id)

    delete session_path
    sign_in(users(:host))
    streams = capture_turbo_stream_broadcasts [room, :game] do
      assert_turbo_stream_broadcasts [room, :lobby_players], count: 1 do
        delete remove_player_room_path(room, removed)
      end
    end
    assert_equal "turbo-frame[data-game-player='#{removed.id}']", streams.sole["targets"]
    assert_equal ["Даня"], room.players.pluck(:name)
    removed_browser.get play_room_path(room_id: room.id), headers: { "Turbo-Frame" => "player_game" }
    removed_browser.assert_redirected_to join_room_path
    removed_browser.follow_redirect!(headers: { "Turbo-Frame" => "player_game" })
    removed_browser.assert_dom "meta[name='turbo-visit-control'][content='reload']"
  end

  private

  def join_player(room, name)
    open_session do |browser|
      browser.post join_room_path, params: { entry: { code: room.code, name: } }
      browser.assert_redirected_to play_room_path(room_id: room.id)
    end
  end

  def sign_in(user)
    post session_path, params: { email_address: user.email_address, password: "TestHost2026" }
    assert_redirected_to quizzes_path
  end
end
