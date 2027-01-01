# Turns a board's last section into a checklist and back, and ticks its items. Like adding and deleting stickies, anyone
# with the board's address can do both: most boards have no owner.
class ChecklistsController < ApplicationController
  before_action :find_section
  around_action { |_, change| while_unlocked(@board, &change) }

  def update
    return head :unprocessable_entity unless chosen?(:on)

    on = params[:on].to_s == "true"
    return head :unprocessable_entity if on && !@section.checklist? && !@section.can_become_checklist?

    @section.show_as_checklist(on)
    checklist_changed(@board, @section)
    render :json => { :id => @section.id, :checklist => @section.checklist? }
  end

  # The section is where this browser last saw the sticky. Ticking one that has moved since, or whose section is
  # no longer a checklist, is refused: the person would not see what they had done.
  def tick
    point = @section.points.find_by(:id => params[:point_id]) if @section.checklist?
    return head :unprocessable_entity unless point && chosen?(:done)

    point.complete(params[:done].to_s == "true")
    stickies_changed(@board, point.id)
    render :json => point.to_json(:methods => Point::SHOWN)
  end

  private

  # Ids are easy to guess, so this needs the board's name as well, as adding a sticky does.
  def find_section
    @board = Retro.at(params[:retro_id], params[:retro_name])
    @section = @board && @board.sections.find_by(:id => params[:section_id])
    head :unprocessable_entity unless @section
  end

  def chosen?(name)
    %w[true false].include?(params[name].to_s)
  end
end
