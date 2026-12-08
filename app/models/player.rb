class Player < ApplicationRecord
  belongs_to :room, inverse_of: :players
  has_many :answers, dependent: :destroy, inverse_of: :player
  has_one :hint, dependent: :destroy, inverse_of: :player

  attr_readonly :room_id

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true
  validate :room_is_in_lobby, on: :create

  after_commit :broadcast_lobby_update, on: %i[create destroy]
  after_update_commit -> { broadcast_lobby_update }, if: :saved_change_to_ready?
  after_destroy_commit :broadcast_removal

  private

  def room_is_in_lobby
    errors.add(:room, :joining_closed) if room && !room.lobby?
  end

  def broadcast_lobby_update
    return unless room&.lobby? && !room.destroyed?

    Turbo::StreamsChannel.broadcast_action_to room, :lobby_players, action: :reload_frame,
      target: ActionView::RecordIdentifier.dom_id(room, :lobby_players), render: false
  end

  def broadcast_removal
    return unless room&.lobby? && !room.destroyed?

    Turbo::StreamsChannel.broadcast_action_to room, :game, action: :reload_frame,
      targets: "turbo-frame[data-game-player='#{id}']", render: false
  end
end
