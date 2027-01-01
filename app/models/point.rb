class Point < ActiveRecord::Base
  acts_as_soft_deletable

  # What browsers are told about a sticky, besides its columns.
  SHOWN = [:votes_count, :done].freeze

  belongs_to :section
  has_many :votes
  has_one :completion

  # Takes in another sticky: its votes move here and it is deleted, or nothing changes.
  # The result is done only if both were.
  def merge!(other, message)
    transaction do
      update!(:message => message)
      other.votes.update_all(:point_id => id)
      complete(done && other.done)
      other.destroy
    end
  end

  def votes_count
    votes.count
  end

  # Ticked as done, which shows while its section is a checklist.
  def done
    completion.present?
  end

  # Says which it should be, so that two people ticking at once agree.
  def complete(done)
    done ? Completion.create_or_find_by!(:point_id => id) : Completion.where(:point_id => id).delete_all
    association(:completion).reset
  end
end
