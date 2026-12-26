require "prawn"
require "prawn/table"

class RetroPdf
  FONTS = Rails.root.join("vendor/fonts")
  FAMILIES = {
    "Archivo" => %w[Archivo-Regular Archivo-Bold],
    "Noto Sans" => %w[NotoSans-Regular NotoSans-Bold],
    "DejaVu Sans" => %w[DejaVuSans DejaVuSans-Bold],
    "Thai" => %w[NotoSansThai-Regular NotoSansThai-Bold],
    "Devanagari" => %w[NotoSansDevanagari-Regular NotoSansDevanagari-Bold],
    "Emoji" => %w[NotoEmoji-Regular NotoEmoji-Regular],
    "CJK" => %w[DroidSansFallback DroidSansFallback]
  }.freeze

  INK = "17203A"
  INK_SOFT = "38405A"
  LINE = "D5DAE6"

  # Sections take the board's colours, in the board's order. Notes use a paler shade, to be kind to printers.
  Colour = Struct.new(:full, :pale)
  COLOURS = {
    "blue" => Colour.new("9CCBEE", "E3F0FA"),
    "orange" => Colour.new("F7A88F", "FDE6DF"),
    "yellow" => Colour.new("F6C945", "FDF2CD"),
    "green" => Colour.new("A9D99B", "E7F5E3"),
    "purple" => Colour.new("CDB9F0", "F1EBFB"),
    "aqua" => Colour.new("9FDDD2", "E4F6F2")
  }.freeze

  VOTES_WIDTH = 100

  # A table row can't run over to the next page, so a long note is spread over several rows.
  # The widest letters (Chinese, for example) fit about 32 to a line.
  LETTERS_PER_LINE = 32
  LINES_PER_ROW = 10

  # Prawn drops a line that is taller than the cell it measured, which happens when one line mixes
  # fonts. This cell always draws every line, and can read right to left for Hebrew and Arabic.
  # Bold is set on the text as well as the cell, or letters from the fallback fonts would lose it.
  class NoteCell < Prawn::Table::Cell::Text
    attr_writer :direction

    protected

    def text_box(extra_options = {})
      options = { :direction => @direction || :ltr }
      options[:height] = extra_options[:height] + 1000 if extra_options[:height]
      styles = @text_options[:style] == :bold ? [:bold] : []
      Prawn::Text::Formatted::Box.new([{ :text => @content, :styles => styles }],
        @text_options.merge(extra_options).merge(options).merge(:document => @pdf))
    end
  end

  # Shows votes as the board does: a dot for each vote, up to six, then the number.
  class VotesCell < NoteCell
    DOTS = 6
    RADIUS = 2.6
    STEP = 8

    def draw_content
      dots = [content.to_i, DOTS].min
      @pdf.fill_color INK
      dots.times { |dot| @pdf.fill_circle [RADIUS + dot * STEP, @pdf.cursor - 7], RADIUS }
      @pdf.indent(dots.zero? ? 0 : dots * STEP + 3) { super }
    end
  end

  def initialize(retro)
    @retro = retro
  end

  def render
    @pdf = Prawn::Document.new(:compress => true, :margin => [44, 48, 66, 48],
      :info => { :Title => CGI.unescapeHTML(@retro.name), :Creator => "IdeaBoardz" })
    FAMILIES.each do |family, (normal, bold)|
      @pdf.font_families.update(family => { :normal => "#{FONTS}/#{normal}.ttf", :bold => "#{FONTS}/#{bold}.ttf" })
    end
    @pdf.fallback_fonts = FAMILIES.keys.drop(1)
    @pdf.font "Archivo"
    @logo = PdfLogo.new(@pdf)

    header
    @retro.sections.each_with_index { |section, index| section_table(section, colour(index)) }
    footer

    @pdf.render
  end

  private

  def header
    @pdf.move_down @logo.draw([0, @pdf.cursor], :width => 132) + 26
    heading @retro.name, :size => 26, :style => :bold
    @pdf.fill_color INK_SOFT
    heading @retro.description, :size => 12.5
    @pdf.fill_color INK
    @pdf.move_down 20
  end

  def heading(stored, options)
    prepared = PdfText.new(stored)
    return if prepared.text.blank?

    styles = [options.delete(:style)].compact
    options = options.merge(:align => :right, :direction => :rtl) if prepared.rtl?
    @pdf.font(prepared.rtl? ? "DejaVu Sans" : "Archivo") do
      @pdf.formatted_text [{ :text => prepared.text, :styles => styles }], options
    end
    @pdf.move_down 4
  end

  # At the foot of every page: where the board was made, and the page number.
  def footer
    host = URI(ApplicationHelper::SITE_URL).host
    pages = @pdf.page_count
    @pdf.repeat(:all, :dynamic => true) do
      @pdf.canvas do
        left = 48
        right = @pdf.bounds.right - 48
        @pdf.fill_color LINE
        @pdf.fill_rectangle [left, 48], right - left, 0.75
        @logo.draw_note([left + 4, 32], :size => 7)
        @pdf.formatted_text_box [{ :text => "Made with IdeaBoardz at ", :color => INK_SOFT },
          { :text => host, :color => INK, :styles => [:bold], :link => ApplicationHelper::SITE_URL }],
          :at => [left + 14, 37], :width => 300, :size => 9
        @pdf.text_box "Page #{@pdf.page_number} of #{pages}",
          :at => [right - 100, 37], :width => 100, :align => :right, :size => 9
      end
    end
  end

  def colour(index)
    COLOURS.fetch(ApplicationController.helpers.get_sticky_color(index))
  end

  def section_table(section, colour)
    points = section.points.sort_by.with_index { |point, index| [-point.votes.length, index] }
    band = { :background_color => colour.full, :font_style => :bold, :size => 14, :padding => [7, 10, 8, 10], :borders => [] }
    rows = [[cell(CGI.unescapeHTML(section.name.to_s), band), cell("Votes", band.merge(:size => 11, :padding => [10, 10, 8, 10]))]]
    points.each do |point|
      parts = note_rows(CGI.unescapeHTML(point.message.to_s))
      parts.each_with_index do |(part, joins), number|
        # A white gap parts one note from the next, and a thin line the texts of a merged note.
        # The rows of a long text sit close together, so it reads as one block.
        border = { nil => [3, "FFFFFF"], :merged => [0.75, colour.full] }[joins]
        above = joins == :continued ? 5 : 8
        below = parts.dig(number + 1, 1) == :continued ? 0 : 9
        look = { :background_color => colour.pale, :padding => [above, 10, below, 10], :leading => 2, :borders => [] }
        look.merge!(:borders => [:top], :border_width => border[0], :border_color => border[1]) if border
        votes = number.zero? ? point.votes.length.to_s : ""
        rows << [cell(part, look), VotesCell.new(@pdf, [0, 0], look.merge(:content => votes))]
      end
    end

    table = @pdf.make_table(rows, :column_widths => [@pdf.bounds.width - VOTES_WIDTH, VOTES_WIDTH], :header => true)
    # Keep the section's name with its first note.
    @pdf.start_new_page if table.row_heights.first(2).sum > @pdf.cursor && @pdf.cursor < @pdf.bounds.top - 1
    table.draw
    @pdf.move_down 22
  end

  def cell(text, options = {})
    prepared = PdfText.new(CGI.escapeHTML(text))
    options = options.merge(:content => prepared.text)
    options.merge!(:font => "DejaVu Sans", :align => :right, :direction => :rtl) if prepared.rtl?
    NoteCell.new(@pdf, [0, 0], options)
  end

  # The rows a note needs, each with how it joins the row above: nil for the note's first row,
  # :merged for the next text of a merged note, :continued for the rest of a long text.
  def note_rows(message)
    texts = message.gsub(/\r\n?/, "\n").split(/^-{3,}[ \t]*$/).map(&:strip).reject(&:empty?)
    texts = [""] if texts.empty?
    texts.each_with_index.flat_map do |text, index|
      split(text).each_with_index.map do |part, number|
        [part, number.positive? ? :continued : (:merged if index.positive?)]
      end
    end
  end

  # Cuts a long note between words, or inside a word that is longer than a row.
  def split(message)
    parts = [""]
    lines = 0
    message.each_line do |line|
      line.scan(/.{1,#{LETTERS_PER_LINE * LINES_PER_ROW}}(?:\s|\z)|.{1,#{LETTERS_PER_LINE * LINES_PER_ROW}}/m) do |piece|
        height = (piece.length / LETTERS_PER_LINE.to_f).ceil
        if lines + height > LINES_PER_ROW && lines.positive?
          parts << ""
          lines = 0
        end
        parts.last << piece
        lines += height
      end
    end
    parts.map(&:chomp)
  end
end
