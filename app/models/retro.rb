class Retro < ActiveRecord::Base
  MAX_SECTIONS = 12
  TOO_MANY_SECTIONS = "A board can have up to #{MAX_SECTIONS} sections."
  MAX_NAME_LENGTH = 255

  # Raised with a message for the person editing the board.
  class EditError < StandardError; end

  # Raised when someone tries to change a board that its owner has locked.
  class Locked < StandardError; end
  LOCKED = "This board is locked. Nobody can change it until its owner unlocks it."

  has_many :sections
  has_many :points, :through => :sections
  has_many :former_names, class_name: "FormerRetroName"
  has_one :board_lock
  belongs_to :created_by , class_name: "User" , foreign_key: "user_id" ,optional: true
  validates_format_of :name, without: /\./i, message: "You cannot include dot(.) in the Retro's Name."
  has_and_belongs_to_many :users

  # The board at an address, which takes both its id and its name.
  # An address from before the board was renamed still finds it.
  def self.at(id, name)
    find_by(id: id, name: name) || find_by_former_name(id, name)
  end

  def self.at!(id, name)
    at(id, name) || raise(ActiveRecord::RecordNotFound, "No board at this address")
  end

  def self.find_by_former_name(id, name)
    find_by(id: id) if FormerRetroName.exists?(retro_id: id, name: name.to_s)
  end

  # Only the board's owner can edit, lock or delete it: the person who was logged in when they created it, or who
  # logged in later from the same browser.
  def editable_by?(user)
    user.present? && user_id.present? && user_id == user.id
  end

  def locked?
    board_lock.present?
  end

  # Says which it should be, so that doing it twice does no harm. Waits for changes that are already being saved.
  def show_as_locked(on)
    with_lock { on ? BoardLock.find_or_create_by!(:retro_id => id) : BoardLock.where(:retro_id => id).delete_all }
    association(:board_lock).reset
  end

  # Every change to a board's stickies goes through here. Many can run at once, but none while the board is being
  # locked or deleted, so nothing is added to a board that has just been deleted.
  def while_unlocked
    transaction do
      self.class.lock("LOCK IN SHARE MODE").find(id)
      raise Locked if BoardLock.exists?(:retro_id => id)

      yield
    end
  end

  # Removes the board and everything on it for good, the copies kept of its deleted stickies included, or nothing
  # if it fails partway. Nothing can bring it back.
  def erase!
    with_lock do
      sections = Section.where(:retro_id => id).ids
      points = [Point, Point::Deleted].map { |kind| kind.where(:section_id => sections) }
      points.flat_map(&:ids).each_slice(1000) do |ids|
        [Vote, Completion].each { |kind| kind.where(:point_id => ids).delete_all }
      end
      points.each(&:delete_all)
      Checklist.where(:section_id => sections).delete_all
      [Section, FormerRetroName, BoardLock, HABTM_Users].each { |kind| kind.where(:retro_id => id).delete_all }
      delete
    end
  end

  # Renames the board and its sections and adds new ones, or changes nothing and raises EditError.
  # Takes names as typed: section_names by section id, and a list of new_sections, where blanks are skipped.
  def edit(name:, section_names: {}, new_sections: [])
    added = new_sections.map { |title| tidy(title) }.reject(&:empty?)
    if added.any? && sections.size + added.size > MAX_SECTIONS
      raise EditError, TOO_MANY_SECTIONS
    end

    with_lock do
      raise EditError, LOCKED if locked?

      rename(tidy(name))
      sections.each do |section|
        title = section_names[section.id.to_s]
        section.update!(name: section_title(title)) unless title.nil? || same?(section.name, title)
      end
      added.each { |title| sections.create!(name: section_title(title)) }
    end
  end

  # A new board with the same sections, where a checklist is a checklist again. Stickies, votes and ticks stay here,
  # except that with_open_actions brings along what is still unticked. Takes names as typed, or raises EditError.
  def copy(name:, description:, owner: nil, with_open_actions: false)
    raise EditError, TOO_MANY_SECTIONS if sections.size > MAX_SECTIONS

    transaction do
      board = Retro.create!(name: board_name(tidy(name)), description: CGI.escapeHTML(description.to_s),
                            terms_version_accepted: "v1", created_by: owner, users: [owner].compact)
      sections.includes(:checklist).order(:id).each do |section|
        copied = board.sections.create!(name: section.name)
        copied.show_as_checklist(true) if section.checklist?
        copied.add_stickies(section.open_items.order(:id).pluck(:message)) if with_open_actions
      end
      board
    end
  end

  # The sections that are checklists.
  def checklist_ids
    Checklist.where(:section_id => section_ids).pluck(:section_id).sort
  end

  # Stickies are cached under the address they were asked for, so clear them for every name the board has had.
  def clear_points_cache(names = known_names)
    names.each { |known| Rails.cache.delete(self.class.points_cache_key(id, known)) }
  end

  # Its name now and those it had before.
  def known_names
    [name, *former_names.pluck(:name)]
  end

  def self.points_cache_key(id, name)
    "board_#{name}_#{id}"
  end

  private

  def rename(new_name)
    return if same?(name, new_name)

    new_name = board_name(new_name)
    former_names.find_or_create_by!(name: name) if name.present?
    update!(name: new_name)
  end

  def board_name(title)
    raise EditError, "A board needs a name." if title.empty?
    raise EditError, "A board's name can't contain a dot (.)." if title.include?(".")

    stored(title, "board's name")
  end

  def section_title(title)
    raise EditError, "Every section needs a name." if tidy(title).empty?

    stored(tidy(title), "section's name")
  end

  # Names are stored with their HTML escaped, as they are when a board is created.
  def stored(text, what)
    CGI.escapeHTML(text).tap do |escaped|
      raise EditError, "That #{what} is too long." if escaped.length > MAX_NAME_LENGTH
    end
  end

  def same?(stored_name, typed)
    tidy(CGI.unescapeHTML(stored_name.to_s)) == tidy(typed)
  end

  def tidy(text)
    text.to_s.gsub(/[[:cntrl:]]+/, " ").strip
  end
end
