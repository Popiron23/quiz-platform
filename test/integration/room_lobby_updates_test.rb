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
    assert_dom "#host_game aside turbo-cable-stream-source", count: 1 do |sources|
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
    assert_dom "turbo-frame##{frame_id} li span:not([aria-hidden])", "Лера"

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

  private

  def sign_in(user)
    post session_path, params: { email_address: user.email_address, password: "TestHost2026" }
    assert_redirected_to quizzes_path
  end
end
