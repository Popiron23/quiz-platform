class AddReadyToPlayers < ActiveRecord::Migration[8.1]
  def change
    add_column :players, :ready, :boolean, default: false, null: false
  end
end
