module GameReportsHelper
  def game_completion_time(room)
    finished_at = room.finished_at.in_time_zone("Europe/Moscow")
    time_tag finished_at, l(finished_at, format: "%d.%m.%Y, %H:%M МСК")
  end
end
