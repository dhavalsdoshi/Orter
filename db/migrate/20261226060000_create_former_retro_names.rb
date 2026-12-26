# A board's name is part of its address. When a board is renamed, its old name is kept here
# so that links already shared keep working.
class CreateFormerRetroNames < ActiveRecord::Migration[8.1]
  def change
    create_table :former_retro_names, :charset => "utf8mb4" do |t|
      t.bigint :retro_id, :null => false
      t.string :name, :null => false
      t.timestamps
      t.index :retro_id
    end
  end
end
