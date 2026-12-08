class AnswerOption < ApplicationRecord
  belongs_to :question, inverse_of: :answer_options
  has_many :answers, inverse_of: :answer_option
  has_many :rounds_as_correct_option, class_name: "Round", foreign_key: :correct_option_id, inverse_of: :correct_option
  has_many :hints_as_wrong_option, class_name: "Hint", foreign_key: :wrong_option_id, inverse_of: :wrong_option

  before_destroy :protect_round_history

  validates :text, presence: true
  validates :position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :question_id }
  validates :correct, inclusion: { in: [true, false] }
  validates :correct, uniqueness: { scope: :question_id }, if: :correct?

  private

  def protect_round_history
    return unless answers.exists? || rounds_as_correct_option.exists? || hints_as_wrong_option.exists?

    errors.add(:base, :used_in_game)
    throw :abort
  end
end
