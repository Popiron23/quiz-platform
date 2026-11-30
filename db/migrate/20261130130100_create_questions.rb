class CreateQuestions < ActiveRecord::Migration[8.1]
  def change
    create_table :questions do |t|
      t.references :quiz, null: false, foreign_key: true, index: false
      t.text :text, null: false
      t.integer :position, null: false
      t.integer :time_limit_seconds, default: 20, null: false

      t.timestamps

      t.index %i[quiz_id position], unique: true
      t.check_constraint "position > 0", name: "questions_position_positive"
      t.check_constraint "time_limit_seconds > 0", name: "questions_time_limit_positive"
    end
  end
end
