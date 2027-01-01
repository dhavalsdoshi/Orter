# Marks a board that its owner has locked: people can read and export it, and nobody can change it.
class BoardLock < ApplicationRecord
  belongs_to :retro
end
