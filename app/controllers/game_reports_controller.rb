class GameReportsController < ApplicationController
  def index
    @rooms = finished_rooms.left_joins(:players)
      .select("rooms.*, COUNT(players.id) AS players_count")
      .group("rooms.id")
      .order(finished_at: :desc, id: :desc)
  end

  def show
    @room = finished_rooms.find(params[:id])
    @leaderboard = @room.leaderboard
    @question_statistics = @room.question_statistics
  end

  private

  def finished_rooms
    Room.finished.where(quiz: Current.user.quizzes).includes(:quiz)
  end
end
