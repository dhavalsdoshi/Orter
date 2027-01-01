class VotesController < ApplicationController
  # Sticky ids are easy to guess, so a vote needs the board's name as well, as adding a sticky does.
  around_action do |_, change|
    @board = Retro.at(params[:retro_id], params[:retro_name])
    @board ? while_unlocked(@board, &change) : change.call
  end

  def create
    point = @board && @board.points.find_by(:id => params[:point_id])
    vote = Vote.new(:point => point)
    respond_to do |format|
      if point && vote.save
        stickies_changed(@board, point.id)
        format.json  { render :json => vote.to_json, :status => :created }
      else
        format.json  { render :json => {:error => "This sticky isn't on this board"}.to_json, :status => :unprocessable_entity }
      end
    end
  end

end
