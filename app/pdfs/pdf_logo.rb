# Draws the site's logo in a PDF. It reads the same artwork the pages use, so the two always match.
class PdfLogo
  ARTWORK = Rails.root.join("app/views/shared/_logo.html.erb")
  INK = "17203A"
  NOTE = "D9541E"

  def initialize(pdf)
    @pdf = pdf
    svg = Nokogiri::XML(ARTWORK.read)
    @left, @top, @width, @height = svg.root["viewBox"].split.map(&:to_f)
    @letters = svg.css("path").map { |path| path["d"] }
    @note = %w[x y width height].map { |name| svg.at_css("rect")[name].to_f }
    @tilt = svg.at_css("rect")["transform"][/-?[\d.]+/].to_f
  end

  # Draws the whole logo with its top left corner at the given point, and returns its height.
  def draw(at, width:)
    @corner = at
    @scale = width / @width
    @pdf.fill_color INK
    @letters.each { |letter| @pdf.fill { trace(letter) } }
    x, y, side, = @note
    square([x + side / 2, y + side / 2], side * @scale)
    @height * @scale
  end

  # The logo's tilted sticky note on its own, as a small mark.
  def draw_note(centre, size:)
    @corner = [0, 0]
    tilted_square(centre, size)
  end

  private

  def square(centre, size)
    tilted_square(point(*centre), size)
  end

  def tilted_square(centre, size)
    @pdf.fill_color NOTE
    @pdf.rotate(-@tilt, :origin => centre) do
      @pdf.fill_rectangle [centre[0] - size / 2, centre[1] + size / 2], size, size
    end
    @pdf.fill_color INK
  end

  # The artwork's outlines are made of moves (M), lines (L) and quadratic curves (Q).
  def trace(outline)
    here = nil
    outline.scan(/([MLQZ])([^MLQZ]*)/) do |command, numbers|
      points = numbers.split.map(&:to_f).each_slice(2).map { |x, y| point(x, y) }
      case command
      when "M" then @pdf.move_to(here = points[0])
      when "L" then @pdf.line_to(here = points[0])
      when "Q"
        # PDF only has cubic curves, so the one control point becomes two.
        control, finish = points
        @pdf.curve_to(finish, :bounds => [toward(here, control), toward(finish, control)])
        here = finish
      when "Z" then @pdf.close_path
      end
    end
  end

  def toward(from, to)
    from.zip(to).map { |a, b| a + (b - a) * 2 / 3 }
  end

  # The artwork measures down from its top edge; a PDF measures up from the bottom.
  def point(x, y)
    [@corner[0] + (x - @left) * @scale, @corner[1] - (y - @top) * @scale]
  end
end
