class Answer < ApplicationRecord
  belongs_to :round, inverse_of: :answers
  belongs_to :player, inverse_of: :answers
  belongs_to :answer_option, inverse_of: :answers

  attr_readonly :round_id, :player_id, :answer_option_id, :received_at, :points

  validates :received_at, presence: true
  validates :player_id, uniqueness: { scope: :round_id }
  validate :player_matches_room
  validate :option_matches_question
  validate :option_available_with_hint
  validate :inside_round_window, on: :create

  before_create :calculate_points

  private

  def player_matches_room
    errors.add(:player, :wrong_room) if round && player && player.room_id != round.room_id
  end

  def option_matches_question
    if round && answer_option && answer_option.question_id != round.question_id
      errors.add(:answer_option, :wrong_question)
    end
  end

  def inside_round_window
    return unless round && received_at

    errors.add(:received_at, :outside_round) unless round.accepting_answers_at?(received_at)
  end

  def option_available_with_hint
    hint = hint_for_round
    return unless hint && round
    return if hint.allows?(answer_option_id, correct_option_id: round.correct_option_id)

    errors.add(:answer_option, :hidden_by_hint)
  end

  def hint_for_round
    hint = player&.hint
    hint if hint&.round_id == round_id
  end

  def calculate_points
    full_points = round.points_for(answer_option, at: received_at)
    self.points = hint_for_round ? full_points / 2 : full_points
  end
end
