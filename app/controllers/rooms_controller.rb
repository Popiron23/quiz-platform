class RoomsController < ApplicationController
  before_action :find_room, only: %i[show players advance stop remove_player]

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
    @round = @room.current_round
    @now = Time.current
    @round_open = @round&.accepting_answers_at?(@now)

    if @room.lobby?
      load_players
    elsif @room.finished? || (@round && !@round_open)
      load_results
    end
  end

  def players
    load_players
    render partial: "lobby_players"
  end

  def remove_player
    @room.remove_player!(params[:player_id])
    redirect_to @room, status: :see_other
  rescue Room::InvalidTransition => error
    redirect_to @room, alert: error.message, status: :see_other
  end

  def advance
    @room.with_lock do
      if @room.current_round&.id.to_s != params[:round_id].to_s
        raise Room::InvalidTransition, "Комната уже перешла к другому раунду."
      end

      if @room.lobby? || @room.next_question
        @room.start_next_round!
      else
        @room.finish!
      end
    end

    redirect_to @room, status: :see_other
  rescue Room::InvalidTransition => error
    redirect_to @room, alert: error.message, status: :see_other
  end

  def stop
    @room.stop!
    redirect_to @room, status: :see_other
  end

  private

  def find_room
    @room = Room.where(quiz: Current.user.quizzes).includes(:quiz).find(params[:id])
  end

  def load_players
    @players = @room.players.order(:id).to_a
  end

  def load_results
    @leaderboard = @room.leaderboard
    return if @room.finished?

    @another_question = @room.next_question.present?
    earned = @round.answers.pluck(:player_id, :points).to_h
    @leaderboard.each { |entry| entry[:earned] = earned.fetch(entry[:player_id], 0) }
  end
end
