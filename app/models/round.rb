class Round < ApplicationRecord
  BASE_POINTS = 500
  MAX_SPEED_BONUS = 500

  belongs_to :room, inverse_of: :rounds
  belongs_to :question, inverse_of: :rounds
  belongs_to :correct_option, class_name: "AnswerOption", inverse_of: :rounds_as_correct_option
  has_many :answers, dependent: :destroy, inverse_of: :round
  has_many :hints, dependent: :destroy, inverse_of: :round

  attr_readonly :room_id, :question_id, :correct_option_id, :position, :started_at, :ends_at

  validates :position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :room_id }
  validates :question_id, uniqueness: { scope: :room_id }
  validates :started_at, presence: true
  validates :ends_at, presence: true
  validate :matches_room_quiz
  validate :correct_option_matches_question
  validate :ends_after_start

  after_create_commit -> { room.broadcast_game_update }
  after_update_commit -> { room.broadcast_game_update }, if: :saved_change_to_closed_at?

  def submit_answer!(player:, answer_option:, received_at: Time.current)
    room.with_lock do
      reload
      answer = answers.create!(player: player.reload, answer_option:, received_at:)
      update!(closed_at: answers.maximum(:received_at)) if answers.count == room.players.count
      answer
    end
  end

  def supports_hint?
    question.answer_options.size.between?(3, 4)
  end

  def use_hint!(player:)
    room.with_lock do
      reload
      unless player.room_id == room_id && accepting_answers_at?(Time.current) && !answers.exists?(player_id: player.id)
        raise Room::InvalidTransition, "Подсказка доступна во время вопроса до отправки ответа."
      end

      existing_hint = player.reload.hint
      return existing_hint if existing_hint&.round_id == id
      raise Room::InvalidTransition, "Ты уже использовал подсказку в этой игре." if existing_hint
      raise Room::InvalidTransition, "Подсказка доступна для вопросов с тремя или четырьмя вариантами." unless supports_hint?

      wrong_option = question.answer_options.reject { |option| option.id == correct_option_id }.sample
      hints.create!(player:, wrong_option:)
    end
  end

  def closes_at
    closed_at || ends_at
  end

  def accepting_answers_at?(time)
    persisted? && room.playing? && time >= started_at && time < closes_at
  end

  def points_for(answer_option, at:)
    return 0 unless answer_option.id == correct_option_id && accepting_answers_at?(at)

    duration = ends_at.to_r - started_at.to_r
    remaining = ends_at.to_r - at.to_r
    BASE_POINTS + (MAX_SPEED_BONUS * remaining / duration).floor
  end

  private

  def matches_room_quiz
    errors.add(:question, :wrong_quiz) if room && question && question.quiz_id != room.quiz_id
  end

  def correct_option_matches_question
    return unless correct_option && question

    if correct_option.question_id != question.id || !correct_option.correct?
      errors.add(:correct_option, :invalid_choice)
    end
  end

  def ends_after_start
    errors.add(:ends_at, :before_start) if started_at && ends_at && ends_at <= started_at
  end
end
