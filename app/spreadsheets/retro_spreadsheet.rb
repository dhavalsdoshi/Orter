# The Excel export: a real .xlsx workbook with one sheet per section.
class RetroSpreadsheet
  # Excel refuses to open a workbook that breaks either of these limits.
  LETTERS_PER_CELL = 32_767
  LETTERS_PER_SHEET_NAME = 31

  def initialize(retro)
    @retro = retro
  end

  def render
    package = Axlsx::Package.new
    package.use_shared_strings = true
    @workbook = package.workbook
    @title = @workbook.styles.add_style(:b => true, :alignment => { :horizontal => :center, :wrap_text => true })
    @heading = @workbook.styles.add_style(:b => true)
    @text = @workbook.styles.add_style(:alignment => { :wrap_text => true, :vertical => :top })
    @number = @workbook.styles.add_style(:alignment => { :vertical => :top })

    @sheet_names = []
    @retro.sections.each { |section| add_sheet(section) }
    @workbook.add_worksheet(:name => "Board") if @retro.sections.empty?
    package.to_stream.read
  end

  private

  def add_sheet(section)
    name = plain(section.name)
    points = section.points.sort_by.with_index { |point, index| [-point.votes.length, index] }

    @workbook.add_worksheet(:name => sheet_name(name)) do |sheet|
      headings = section.checklist? ? %w[Point Votes Done] : %w[Point Votes]
      sheet.add_row [name] + [nil] * (headings.size - 1), :style => @title, :types => [:string] * headings.size
      sheet.merge_cells section.checklist? ? "A1:C1" : "A1:B1"
      sheet.add_row headings, :style => @heading
      points.each do |point|
        # A note too long for one cell carries on in the row below.
        cells = plain(point.message).scan(/.{1,#{LETTERS_PER_CELL}}/m)
        cells = [""] if cells.empty?
        cells.each_with_index do |cell, index|
          # Typed as text, so a note that starts with "=" is never run as a formula.
          row = [cell, index.zero? ? point.votes.length : nil]
          row << (index.zero? && point.done ? "Yes" : nil) if section.checklist?
          sheet.add_row row, :types => [:string, :integer, :string].first(row.size),
            :style => [@text, @number, @number].first(row.size), :escape_formulas => true
        end
      end
      sheet.column_widths 80, 10, 10
    end
  end

  def plain(stored)
    CGI.unescapeHTML(stored.to_s).scrub("").gsub(/\r\n?/, "\n").gsub(/[[:cntrl:]&&[^\n\t]]/, "")
  end

  # Sheet names can't be empty, repeat, hold any of \ / ? * : [ ], or start or end with an apostrophe.
  def sheet_name(title)
    base = title.gsub(%r{[\\/?*:\[\]]}, " ").squish.gsub(/\A'+|'+\z/, "")
    base = "Section" if base.empty? || base.casecmp?("history")
    name = shorten(base, "")
    number = 1
    name = shorten(base, " (#{number += 1})") while @sheet_names.include?(name.downcase)
    @sheet_names << name.downcase
    name
  end

  # Excel counts an emoji as two letters.
  def shorten(base, ending)
    base = base.chop while (base + ending).encode("UTF-16LE").bytesize / 2 > LETTERS_PER_SHEET_NAME
    base.strip + ending
  end
end
