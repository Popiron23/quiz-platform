class CreateRounds < ActiveRecord::Migration[8.1]
  def change
    create_table :rounds do |t|
      t.references :room, null: false, foreign_key: true, index: false
      t.references :question, null: false, foreign_key: true
      t.references :correct_option, null: false, foreign_key: { to_table: :answer_options }
      t.integer :position, null: false
      t.datetime :started_at, null: false
      t.datetime :ends_at, null: false

      t.timestamps

      t.index %i[room_id position], unique: true
      t.index %i[room_id question_id], unique: true
      t.check_constraint "position > 0", name: "rounds_position_positive"
      t.check_constraint "ends_at > started_at", name: "rounds_end_after_start"
    end
  end
end
