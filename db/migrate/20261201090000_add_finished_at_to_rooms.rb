class AddFinishedAtToRooms < ActiveRecord::Migration[8.1]
  def up
    add_column :rooms, :finished_at, :datetime
    execute <<~SQL
      UPDATE rooms
      SET finished_at = updated_at
      WHERE status = 'finished'
    SQL
  end

  def down
    remove_column :rooms, :finished_at
  end
end
