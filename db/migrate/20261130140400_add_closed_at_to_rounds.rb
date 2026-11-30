class AddClosedAtToRounds < ActiveRecord::Migration[8.1]
  def change
    add_column :rounds, :closed_at, :datetime
  end
end
