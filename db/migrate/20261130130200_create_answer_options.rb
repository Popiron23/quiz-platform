class CreateAnswerOptions < ActiveRecord::Migration[8.1]
  def change
    create_table :answer_options do |t|
      t.references :question, null: false, foreign_key: true, index: false
      t.text :text, null: false
      t.integer :position, null: false
      t.boolean :correct, default: false, null: false

      t.timestamps

      t.index %i[question_id position], unique: true
      t.index :question_id, unique: true, where: "correct = 1", name: "index_answer_options_one_correct_per_question"
      t.check_constraint "position > 0", name: "answer_options_position_positive"
    end
  end
end
