class Section < ActiveRecord::Base
  belongs_to :retro
  has_many :points
  has_one :checklist

  def checklist?
    checklist.present?
  end

  # Only the board's last section can become a checklist. One that stopped being last, because a section was added
  # after it, stays a checklist until someone turns it back.
  def can_become_checklist?
    id == retro.sections.maximum(:id)
  end

  # What is left to do on a checklist. Plain stickies are neither open nor done.
  def open_items
    checklist? ? points.where.missing(:completion) : points.none
  end

  # Anyone on the board can do this, and two people may do it at once.
  def show_as_checklist(on)
    on ? Checklist.create_or_find_by!(:section_id => id) : Checklist.where(:section_id => id).delete_all
    association(:checklist).reset
  end

  # Adds many at once, in order. The messages are as stored: already escaped.
  def add_stickies(messages)
    messages.each_slice(500) { |some| points.insert_all!(some.map { |message| { :message => message } }) }
  end
end
