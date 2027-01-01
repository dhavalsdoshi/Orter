# A section can be a checklist, where each sticky is an item to tick when it is done. Both facts are kept in
# small tables of their own: sections and points hold millions of rows, and adding a column would rebuild them.
class CreateChecklistsAndCompletions < ActiveRecord::Migration[8.1]
  def change
    create_table :checklists, :charset => "utf8mb4" do |t|
      t.bigint :section_id, :null => false
      t.timestamps
      t.index :section_id, :unique => true
    end

    create_table :completions, :charset => "utf8mb4" do |t|
      t.bigint :point_id, :null => false
      t.timestamps
      t.index :point_id, :unique => true
    end
  end
end
