class PlayerRoomsController < ApplicationController
  allow_unauthenticated_access
  before_action :find_player, only: %i[show answer status readiness hint]

  def new
    @code = params[:code] if params[:code].is_a?(String)
  end

  def create
    entry = params.expect(entry: %i[code name])
    @code = entry[:code].to_s.strip
    @name = entry[:name].to_s
    return render_entry_error("Введи шестизначный код комнаты.") unless @code.match?(/\A[0-9]{6}\z/)

    room = Room.open.find_by(code: @code)
    return render_entry_error("Комната с таким кодом не найдена.") unless room

    player = room.players.find_by(id: session[:player_id]) || room.join!(name: @name)
    session[:player_id] = player.id
    redirect_to play_room_path(room_id: room.id), status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    render_entry_error(error.record.errors.full_messages.join(" "))
  end

  def show
    @round = @room.current_round
    @now = Time.current
    @round_open = @round&.accepting_answers_at?(@now)
    @answer = @player.answers.find_by(round: @round) if @round
    load_answer_options if @round_open && !@answer
    if @room.finished?
      @leaderboard = @room.leaderboard
    elsif !@round_open && (next_question = @room.next_question)
      @poll_delay_ms = [next_question.time_limit_seconds * 500, 1500].min
    end
  end

  def status
    no_store
    round = @room.current_round
    render json: { finished: @room.finished?, round_id: round&.id,
      round_open: round&.accepting_answers_at?(Time.current) || false }
  end

  def readiness
    ready = params[:ready]
    return head :bad_request unless %w[0 1].include?(ready)

    @room.set_player_readiness!(@player.id, ready: ready == "1")
    return_to_game
  rescue Room::InvalidTransition => error
    return_to_game(alert: error.message)
  rescue ActiveRecord::RecordNotFound
    redirect_to join_room_path, status: :see_other
  end

  def answer
    received_at = Time.current
    submission = params.expect(answer: %i[round_id answer_option_id])
    round = @room.current_round
    if !round || round.id.to_s != submission[:round_id].to_s
      return return_to_game(alert: "Этот вопрос уже сменился. Посмотри текущий раунд.")
    end

    option = round.question.answer_options.find_by(id: submission[:answer_option_id])
    return return_to_game(alert: "Выбери вариант ответа для этого вопроса.") unless option

    round.submit_answer!(player: @player, answer_option: option, received_at:)
    return_to_game
  rescue ActiveRecord::RecordInvalid => error
    return_to_game(alert: error.record.errors.full_messages.join(" "))
  rescue ActiveRecord::RecordNotUnique
    return_to_game(alert: "Твой ответ на этот вопрос уже сохранён.")
  end

  def hint
    round = @room.current_round
    unless round && round.id.to_s == params[:round_id].to_s
      return return_to_game(alert: "Этот вопрос уже сменился. Посмотри текущий раунд.")
    end

    round.use_hint!(player: @player)
    return_to_game
  rescue Room::InvalidTransition => error
    return_to_game(alert: error.message)
  end

  private

  def load_answer_options
    hint = @player.hint
    @answer_options = @round.question.answer_options.to_a
    @can_use_hint = hint.nil? && @round.supports_hint?
    return unless hint&.round_id == @round.id

    @round_hint = hint
    @answer_options.select! { |option| hint.allows?(option.id, correct_option_id: @round.correct_option_id) }
  end

  def return_to_game(alert: nil)
    redirect_to play_room_path(room_id: @room.id), alert:, status: :see_other
  end

  def find_player
    @player = Player.includes(room: :quiz).find_by(id: session[:player_id], room_id: params[:room_id])
    @room = @player&.room
    return if @room

    redirect_to join_room_path, alert: "Введи код и имя, чтобы войти в комнату.", status: :see_other
  end

  def render_entry_error(message)
    @entry_error = message
    render :new, status: :unprocessable_content
  end
end
