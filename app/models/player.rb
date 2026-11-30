class Player < ApplicationRecord
  belongs_to :room, inverse_of: :players
  has_many :answers, dependent: :destroy, inverse_of: :player

  attr_readonly :room_id

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validate :room_is_in_lobby, on: :create

  private

  def room_is_in_lobby
    errors.add(:room, :joining_closed) if room && !room.lobby?
  end
end
