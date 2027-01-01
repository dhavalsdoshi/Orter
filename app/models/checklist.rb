# Marks a section whose stickies are shown as a list of items to tick.
class Checklist < ApplicationRecord
  belongs_to :section
end
