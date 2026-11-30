class CreateAnswers < ActiveRecord::Migration[8.1]
  def change
    create_table :answers do |t|
      t.references :round, null: false, foreign_key: true, index: false
      t.references :player, null: false, foreign_key: true
      t.references :answer_option, null: false, foreign_key: true
      t.datetime :received_at, null: false
      t.integer :points, default: 0, null: false

      t.timestamps

      t.index %i[round_id player_id], unique: true
      t.check_constraint "points BETWEEN 0 AND 1000", name: "answers_points_in_range"
    end
  end
end
