require "prawn"
require "prawn/table"

class RetroPdf
  def initialize(retro)
    @retro = retro
  end

  def render
    pdf = Prawn::Document.new
    pdf.font "Helvetica"
    pdf.text CGI.unescapeHTML(@retro.name), :size => 18, :align => :center, :style => :bold
    pdf.text CGI.unescapeHTML(@retro.description), :align => :center, :size => 12
    pdf.text " "

    @retro.sections.each do |section|
      pdf.table(rows_for(section), :row_colors => ["FFFFFF", "F5F5F5"], :column_widths => [400, 100]) do
        row(0).font_style = :bold
      end
      pdf.text " "
    end

    pdf.render
  end

  private

  def rows_for(section)
    points = section.points.sort { |a, b| b.votes.length <=> a.votes.length }
    [[CGI.unescapeHTML(section.name), "Votes"]] +
      points.map { |point| [CGI.unescapeHTML(point.message), point.votes.length] }
  end
end
