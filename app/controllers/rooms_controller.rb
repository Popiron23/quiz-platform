class RoomsController < ApplicationController
  def create
    quiz = Current.user.quizzes.find(params[:quiz_id])
    room = quiz.rooms.build

    if room.save
      redirect_to room, notice: "Комната открыта.", status: :see_other
    else
      redirect_to quiz, alert: room.errors.full_messages.join(" "), status: :see_other
    end
  rescue ActiveRecord::RecordNotUnique
    redirect_to quiz, alert: "Этот код уже заняла другая комната. Попробуй открыть комнату ещё раз.", status: :see_other
  end

  def show
    @room = Room.where(quiz: Current.user.quizzes).includes(:quiz).find(params[:id])
    @players = @room.players.order(:id).to_a
  end
end
