# The site's themes: a fixed list, with nothing in the database. The header's button goes through them
# in this order, and the first is the default.
# Each one has a stylesheet, an icon and a sample board; README, "Themes", has the steps for adding one.
class Theme
  attr_reader :id, :name, :bar_colour

  def initialize(id, name, bar_colour)
    @id = id
    @name = name
    @bar_colour = bar_colour # the browser's own bar on phones
  end

  ALL = [
    new("light", "Light", "#FFFFFF"),
    new("dusk", "Dusk", "#14122E")
  ].freeze

  def self.default
    ALL.first
  end

  # From the cookie that theme.js sets: anything unknown is the default.
  def self.find(id)
    ALL.find { |theme| theme.id == id } || default
  end

  def default?
    equal?(ALL.first)
  end

  def next
    ALL[(ALL.index(self) + 1) % ALL.size]
  end

  def sample_board
    default? ? "board-preview.png" : "board-preview-#{id}.webp"
  end
end
