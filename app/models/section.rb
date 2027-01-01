class Section < ActiveRecord::Base
  belongs_to :retro
  has_many :points
  has_one :checklist

  def checklist?
    checklist.present?
  end

  # Anyone on the board can do this, and two people may do it at once.
  def show_as_checklist(on)
    on ? Checklist.create_or_find_by!(:section_id => id) : Checklist.where(:section_id => id).delete_all
    association(:checklist).reset
  end
end
