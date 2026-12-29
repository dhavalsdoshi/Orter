class Point < ActiveRecord::Base
  acts_as_soft_deletable

  belongs_to :section
  has_many :votes

  # Takes in another sticky: its votes move here and it is deleted, or nothing changes.
  def merge!(other, message)
    transaction do
      update!(:message => message)
      other.votes.update_all(:point_id => id)
      other.destroy
    end
  end

  def votes_count
    votes.count
  end
end
