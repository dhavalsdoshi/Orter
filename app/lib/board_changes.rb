# Sends a board's changes to everyone who has it open, over their live connections. Each message is one sticky
# as it is now, the id of one that has gone, whether a section is a checklist, or whether the board is locked or
# deleted. Browsers without a live connection go on asking for changes.
class BoardChanges
  def self.on?
    Rails.configuration.x.live_updates
  end

  def self.stream(board_id)
    "board_#{board_id}"
  end

  # request_id is made up by the browser for this one request, so that it knows its own change when it comes back.
  # Everyone on the board receives it, so it must never be the same twice: that would show which stickies
  # came from one person.
  def initialize(board_id, request_id: nil)
    @board_id = board_id
    @request_id = request_id.to_s[/\A[a-z0-9]{1,40}\z/]
  end

  # Call this once a change is saved. If it can't be sent, the change still stands, and browsers find it when
  # they next check the whole board.
  def tell(*point_ids)
    send_each(point_ids) { |id| sticky(id) }
  end

  def tell_checklist(section_id)
    send_each([section_id]) { |id| { section: { id: id, checklist: Checklist.uncached { Checklist.exists?(section_id: id) } } } }
  end

  def tell_locked
    send_each([@board_id]) { |id| { board: { locked: BoardLock.uncached { BoardLock.exists?(retro_id: id) } } } }
  end

  def tell_deleted
    send_each([@board_id]) { { board: { deleted: true } } }
  end

  def latest_turn
    store.latest_turn(turns)
  end

  private

  def send_each(ids)
    return unless self.class.on?

    ids.each do |id|
      # Messages from different Puma workers can arrive out of order. A turn is taken before the sticky is
      # read, so the message with the highest turn has it as it is now.
      turn = store.next_turn(turns)
      ActionCable.server.broadcast(self.class.stream(@board_id), { turn: turn, request: @request_id }.merge(yield(id)))
    end
  rescue Redis::BaseError => error
    Rails.logger.error "Board changes: #{error.class} #{error.message}"
  end

  def store
    Collaborators.store
  end

  def turns
    "changes:#{@board_id}"
  end

  def sticky(id)
    point = Point.uncached { Point.find_by(id: id)&.as_json(methods: Point::SHOWN) }
    point ? { saved: point } : { removed: id }
  end
end
