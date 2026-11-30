class Player < ApplicationRecord
  belongs_to :room, inverse_of: :players
  has_many :answers, dependent: :destroy, inverse_of: :player

  attr_readonly :room_id

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validate :room_is_in_lobby, on: :create

  after_create_commit :broadcast_lobby_update

  private

  def room_is_in_lobby
    errors.add(:room, :joining_closed) if room && !room.lobby?
  end

  def broadcast_lobby_update
    Turbo::StreamsChannel.broadcast_action_to room, :lobby_players, action: :reload_frame,
      target: ActionView::RecordIdentifier.dom_id(room, :lobby_players), render: false
  end
end
