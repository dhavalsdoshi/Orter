# Marks a sticky that has been ticked as done. It is kept when the section goes back to plain stickies, and when
# the sticky is deleted, so that turning the checklist on again or restoring the sticky brings the tick back.
class Completion < ApplicationRecord
  belongs_to :point
end
