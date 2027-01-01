class Retro < ActiveRecord::Base
  MAX_SECTIONS = 12
  TOO_MANY_SECTIONS = "A board can have up to #{MAX_SECTIONS} sections."
  MAX_NAME_LENGTH = 255

  # Raised with a message for the person editing the board.
  class EditError < StandardError; end

  has_many :sections
  has_many :points, :through => :sections
  has_many :former_names, class_name: "FormerRetroName"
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

  # Only the person who was logged in when they created the board can edit it.
  def editable_by?(user)
    user.present? && user_id.present? && user_id == user.id
  end

  # Renames the board and its sections and adds new ones, or changes nothing and raises EditError.
  # Takes names as typed: section_names by section id, and a list of new_sections, where blanks are skipped.
  def edit(name:, section_names: {}, new_sections: [])
    added = new_sections.map { |title| tidy(title) }.reject(&:empty?)
    if added.any? && sections.size + added.size > MAX_SECTIONS
      raise EditError, TOO_MANY_SECTIONS
    end

    transaction do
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
  def clear_points_cache
    [name, *former_names.pluck(:name)].each { |known| Rails.cache.delete(self.class.points_cache_key(id, known)) }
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
