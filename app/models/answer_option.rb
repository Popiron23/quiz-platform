class AnswerOption < ApplicationRecord
  belongs_to :question, inverse_of: :answer_options

  validates :text, presence: true
  validates :position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :question_id }
  validates :correct, inclusion: { in: [true, false] }
  validates :correct, uniqueness: { scope: :question_id }, if: :correct?
end
