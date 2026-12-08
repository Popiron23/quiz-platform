class Room < ApplicationRecord
  class InvalidTransition < StandardError; end

  belongs_to :quiz, inverse_of: :rooms
  has_many :rounds, -> { order(:position) }, dependent: :destroy, inverse_of: :room
  has_many :players, dependent: :destroy, inverse_of: :room

  attr_readonly :quiz_id, :code

  enum :status, { lobby: "lobby", playing: "playing", finished: "finished" }, validate: true

  scope :open, -> { where(status: %i[lobby playing]) }

  before_validation :generate_code, on: :create
  after_update_commit :broadcast_game_update, if: -> { saved_change_to_status? && finished? }

  validates :code, format: { with: /\A[0-9]{6}\z/ }
  validates :code, uniqueness: { conditions: -> { open } }, unless: :finished?
  validate :quiz_is_ready, on: :create

  def join!(name:)
    with_lock { players.create!(name:) }
  end

  def ready_to_start?
    lobby? && players.exists? && !players.exists?(ready: false)
  end

  def set_player_readiness!(player_id, ready:)
    with_lock do
      require_lobby!
      players.find(player_id).update!(ready:)
    end
  end

  def remove_player!(player_id)
    with_lock do
      require_lobby!
      players.find(player_id).destroy!
    end
  end

  def current_round
    rounds.last
  end

  def next_question
    quiz.questions.where.not(id: rounds.select(:question_id)).first
  end

  def start_next_round!(at: Time.current)
    with_lock do
      previous_round = current_round
      raise InvalidTransition, I18n.t("rooms.errors.finished") if finished?
      raise InvalidTransition, I18n.t("rooms.errors.players_not_ready") if lobby? && !ready_to_start?
      raise InvalidTransition, I18n.t("rooms.errors.round_in_progress") if previous_round && at < previous_round.closes_at

      question = next_question
      raise InvalidTransition, I18n.t("rooms.errors.no_more_questions") unless question
      raise InvalidTransition, I18n.t("rooms.errors.question_not_ready") unless question.ready_to_play?

      round = rounds.create!(question:, correct_option: question.answer_options.find(&:correct?),
        position: (previous_round&.position || 0) + 1, started_at: at, ends_at: at + question.time_limit_seconds.seconds)
      update!(status: :playing) if lobby?
      round
    end
  end

  def finish!(at: Time.current)
    with_lock do
      round = current_round
      raise InvalidTransition, I18n.t("rooms.errors.cannot_finish") unless playing? && round && at >= round.closes_at
      raise InvalidTransition, I18n.t("rooms.errors.questions_remaining") if next_question

      update!(status: :finished, finished_at: at)
    end
  end

  def stop!
    with_lock { update!(status: :finished, finished_at: Time.current) unless finished? }
  end

  def broadcast_game_update
    Turbo::StreamsChannel.broadcast_action_to self, :game, action: :reload_frame,
      targets: "turbo-frame[data-game-room='#{id}']", render: false
  end

  def leaderboard
    scores = Answer.where(player_id: players.select(:id)).group(:player_id).sum(:points)
    ranked_players = players.sort_by { |player| [-scores.fetch(player.id, 0), player.id] }
    last_score = nil
    place = 0

    ranked_players.map.with_index(1) do |player, index|
      score = scores.fetch(player.id, 0)
      place = index if score != last_score
      last_score = score
      { player_id: player.id, name: player.name, points: score, place: }
    end
  end

  def question_statistics
    player_count = players.size
    room_answers = Answer.where(round_id: rounds.select(:id))
    totals = room_answers.group(:round_id).count
    correct_totals = room_answers.joins(:round)
      .where("answers.answer_option_id = rounds.correct_option_id").group(:round_id).count

    rounds.includes(:question).map do |round|
      answered = totals.fetch(round.id, 0)
      correct = correct_totals.fetch(round.id, 0)
      { position: round.position, question: round.question.text, correct:, incorrect: answered - correct,
        skipped: player_count - answered }
    end
  end

  private

  def require_lobby!
    raise InvalidTransition, I18n.t("rooms.errors.lobby_closed") unless lobby?
  end

  def generate_code
    return if code.present?

    10.times do
      candidate = format("%06d", SecureRandom.random_number(1_000_000))
      next if Room.open.exists?(code: candidate)

      self.code = candidate
      return
    end
  end

  def quiz_is_ready
    errors.add(:quiz, :not_ready) if quiz && !quiz.ready_to_play?
  end
end
