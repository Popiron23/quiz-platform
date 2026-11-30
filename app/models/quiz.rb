class Quiz < ApplicationRecord
  belongs_to :user, inverse_of: :quizzes
  has_many :rooms, dependent: :destroy, inverse_of: :quiz
  has_many :questions, -> { order(:position) }, dependent: :destroy, inverse_of: :quiz

  validates :title, presence: true
  validate :complete_in_editor, on: :editor

  def ready_to_play?
    saved_questions = questions.includes(:answer_options).to_a
    saved_questions.any? && saved_questions.all?(&:ready_to_play?)
  end

  private

  def complete_in_editor
    errors.add(:base, :question_required) if questions.empty?

    questions.each do |question|
      errors.add(:base, :question_incomplete, position: question.position) unless question.ready_to_play?
    end
  end
end
