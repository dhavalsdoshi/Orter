require "prawn"
require "prawn/table"

class RetroPdf
  FONTS = Rails.root.join("vendor/fonts")
  FAMILIES = {
    "Noto Sans" => %w[NotoSans-Regular NotoSans-Bold],
    "DejaVu Sans" => %w[DejaVuSans DejaVuSans-Bold],
    "Thai" => %w[NotoSansThai-Regular NotoSansThai-Bold],
    "Devanagari" => %w[NotoSansDevanagari-Regular NotoSansDevanagari-Bold],
    "Emoji" => %w[NotoEmoji-Regular NotoEmoji-Regular],
    "CJK" => %w[DroidSansFallback DroidSansFallback]
  }.freeze

  # A table row can't run over to the next page, so a long note is spread over several rows.
  # The widest letters (Chinese, for example) fit about 32 to a line.
  LETTERS_PER_LINE = 32
  LINES_PER_ROW = 35

  # Prawn drops a line that is taller than the cell it measured, which happens when one line mixes
  # fonts. This cell always draws every line, and can read right to left for Hebrew and Arabic.
  class NoteCell < Prawn::Table::Cell::Text
    attr_writer :direction

    protected

    def text_box(extra_options = {})
      options = { :direction => @direction || :ltr }
      options[:height] = extra_options[:height] + 1000 if extra_options[:height]
      super(extra_options.merge(options))
    end
  end

  def initialize(retro)
    @retro = retro
  end

  def render
    @pdf = Prawn::Document.new(:compress => true)
    FAMILIES.each do |family, (normal, bold)|
      @pdf.font_families.update(family => { :normal => "#{FONTS}/#{normal}.ttf", :bold => "#{FONTS}/#{bold}.ttf" })
    end
    @pdf.fallback_fonts = FAMILIES.keys.drop(1)
    @pdf.font "Noto Sans"

    heading @retro.name, :size => 18, :style => :bold
    heading @retro.description, :size => 12
    @pdf.text " "

    @retro.sections.each do |section|
      section_table(section)
      @pdf.text " "
    end

    @pdf.render
  end

  private

  def heading(stored, options)
    prepared = PdfText.new(stored)
    @pdf.text prepared.text, options.merge(:align => :center, :direction => prepared.rtl? ? :rtl : :ltr)
  end

  def section_table(section)
    points = section.points.sort_by.with_index { |point, index| [-point.votes.length, index] }
    rows = [[cell(CGI.unescapeHTML(section.name.to_s), :font_style => :bold), cell("Votes", :font_style => :bold)]]
    points.each_with_index do |point, index|
      parts = split(CGI.unescapeHTML(point.message.to_s))
      parts.each_with_index do |part, number|
        # The rows of one long note share a colour and have no lines between them.
        look = { :background_color => index.even? ? "F5F5F5" : "FFFFFF", :borders => [:left, :right] }
        look[:borders] += [:top] if number.zero?
        look[:borders] += [:bottom] if number == parts.size - 1
        rows << [cell(part, look), cell(number.zero? ? point.votes.length.to_s : "", look)]
      end
    end
    @pdf.table(rows, :column_widths => [400, 100])
  end

  def cell(text, options = {})
    prepared = PdfText.new(CGI.escapeHTML(text))
    options = options.merge(:content => prepared.text)
    options.merge!(:font => "DejaVu Sans", :align => :right, :direction => :rtl) if prepared.rtl?
    NoteCell.new(@pdf, [0, 0], options)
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
