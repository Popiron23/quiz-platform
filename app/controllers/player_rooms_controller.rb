class PlayerRoomsController < ApplicationController
  allow_unauthenticated_access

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
    @player = Player.includes(room: :quiz).find_by(id: session[:player_id], room_id: params[:room_id])

    if @player
      @room = @player.room
    else
      redirect_to join_room_path, alert: "Введи код и имя, чтобы войти в комнату.", status: :see_other
    end
  end

  private

  def render_entry_error(message)
    @entry_error = message
    render :new, status: :unprocessable_content
  end
end
