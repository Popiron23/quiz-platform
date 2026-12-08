class Hint < ApplicationRecord
  belongs_to :player, inverse_of: :hint
  belongs_to :round, inverse_of: :hints
  belongs_to :wrong_option, class_name: "AnswerOption", inverse_of: :hints_as_wrong_option

  validates :player_id, uniqueness: true
  validate :matches_round

  def allows?(option_id, correct_option_id:)
    option_id == correct_option_id || option_id == wrong_option_id
  end

  private

  def matches_round
    if player && round && player.room_id != round.room_id
      errors.add(:player, "должен участвовать в этой комнате.")
    end
    if wrong_option && round && (wrong_option.question_id != round.question_id || wrong_option.id == round.correct_option_id)
      errors.add(:wrong_option, "должен быть неверным вариантом этого раунда.")
    end
  end
end
