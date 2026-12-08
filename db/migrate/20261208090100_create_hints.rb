class CreateHints < ActiveRecord::Migration[8.1]
  def change
    create_table :hints do |t|
      t.references :player, null: false, foreign_key: true, index: { unique: true }
      t.references :round, null: false, foreign_key: true
      t.references :wrong_option, null: false, foreign_key: { to_table: :answer_options }
      t.timestamps
    end
  end
end
