class CreateRooms < ActiveRecord::Migration[8.1]
  def change
    create_table :rooms do |t|
      t.references :quiz, null: false, foreign_key: true
      t.string :code, null: false
      t.string :status, default: "lobby", null: false

      t.timestamps

      t.index :code, unique: true, where: "status IN ('lobby', 'playing')", name: "index_rooms_on_open_code"
      t.check_constraint "length(code) = 6 AND code NOT GLOB '*[^0-9]*'", name: "rooms_code_six_digits"
      t.check_constraint "status IN ('lobby', 'playing', 'finished')", name: "rooms_valid_status"
    end
  end
end
