# A board its owner has locked has a row here. It is a table of its own, as checklists are, so that deploying it
# doesn't rebuild the boards table.
class CreateBoardLocks < ActiveRecord::Migration[8.1]
  def change
    create_table :board_locks, :charset => "utf8mb4" do |t|
      t.bigint :retro_id, :null => false
      t.timestamps
      t.index :retro_id, :unique => true
    end
  end
end
