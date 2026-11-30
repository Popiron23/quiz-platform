class Question < ApplicationRecord
  belongs_to :quiz, inverse_of: :questions
  has_many :rounds, inverse_of: :question
  has_many :answer_options, -> { order(:position) }, dependent: :destroy, inverse_of: :question

  before_destroy :protect_round_history, prepend: true

  validates :text, presence: true
  validates :position, numericality: { only_integer: true, greater_than: 0 }, uniqueness: { scope: :quiz_id }
  validates :time_limit_seconds, numericality: { only_integer: true, greater_than: 0 }

  def ready_to_play?
    options = answer_options.to_a
    options.size >= 2 && options.one?(&:correct?)
  end

  private

  def protect_round_history
    return unless rounds.exists?

    errors.add(:base, :used_in_game)
    throw :abort
  end
end
