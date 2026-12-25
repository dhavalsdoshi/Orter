module DeeplinksHelper
  # Sections take colours by position, in the order the design uses: sky, coral, sun, leaf, lilac, aqua.
  def get_sticky_color(section_position)
    colors = ["blue", "orange", "yellow", "green", "purple", "aqua"]
    colors[section_position % colors.length]
  end

  # How the board lays out its sections on a wide screen: rows of three, but two
  # per row for two or four sections, and the last four in pairs when rows of three
  # would leave one on its own (7, 10). Narrow screens use fewer columns (site.css).
  def section_columns_class(number_of_sections)
    if number_of_sections <= 1
      "cols-1"
    elsif number_of_sections == 2 || number_of_sections == 4
      "cols-2"
    elsif number_of_sections % 3 == 1
      "cols-3 tail-pairs"
    else
      "cols-3"
    end
  end
end
