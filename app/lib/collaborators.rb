# Who has a board open now, across all Puma workers. Each open tab is an entry like "person:tab" with the
# time it was last heard from. An entry that goes quiet is dropped, so a crash leaves nobody behind.
class Collaborators
  KEPT_FOR = 75 # seconds
  EVERYWHERE = "everywhere"
  SIGNED_IN = "user-" # a person who is logged in is this and their id
  MOST_NAMES = 50

  attr_reader :board_id

  # Workers share the count through Redis. Without REDIS_URL, in development and tests, it stays in memory.
  def self.store
    @store ||= ENV["REDIS_URL"].present? ? RedisStore.new(ENV["REDIS_URL"]) : MemoryStore.new
  end

  # The most live connections at once on each day, for "bin/rails collaborators:peaks".
  def self.peaks
    store.peaks
  end

  def self.anyone_signed_in?(people)
    people.any? { |person| person.start_with?(SIGNED_IN) }
  end

  # The names of those who are logged in. A name that is really an email address is left out.
  def self.names(people)
    ids = people.filter_map { |person| person.delete_prefix(SIGNED_IN) if person.start_with?(SIGNED_IN) }
    User.where(id: ids).where.not("name LIKE ?", "%@%").order(:name).limit(MOST_NAMES).pluck(:name)
  end

  def initialize(board_id)
    @board_id = board_id
  end

  # Also called while a tab stays open, to say that it is still there.
  def join(tab)
    [key, EVERYWHERE].each { |list| store.add(list, tab) }
    store.record_peak(Date.current.iso8601, store.size(EVERYWHERE))
  end

  def leave(tab)
    [key, EVERYWHERE].each { |list| store.remove(list, tab) }
  end

  # Take a turn before reading who is here: whoever has the higher turn has read the later list.
  def next_turn
    store.next_turn(key)
  end

  # People, not tabs.
  def people
    store.entries(key).map { |tab| tab.split(":").first }.uniq.sort
  end

  # Whether these are other people than everyone on the board was last told about. Asking counts as telling them.
  def news?(people)
    summary = Digest::SHA256.hexdigest(people.join(" "))
    return false if store.last_told(key) == summary

    store.told(key, summary)
    true
  end

  private

  def key
    "board:#{board_id}"
  end

  def store
    self.class.store
  end
end
