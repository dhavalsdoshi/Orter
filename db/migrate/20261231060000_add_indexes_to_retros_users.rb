# Finds a person's boards, and a board's people, without reading the whole table.
class AddIndexesToRetrosUsers < ActiveRecord::Migration[8.1]
  def change
    add_index :retros_users, :user_id, if_not_exists: true
    add_index :retros_users, :retro_id, if_not_exists: true
  end
end
