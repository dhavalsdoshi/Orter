class VotesController < ApplicationController

  def create
    vote = Vote.new(
        point_id: params[:point_id]
    )
    respond_to do |format|
      if vote.save
        vote.point.section.retro.clear_points_cache
        format.json  { render :json => vote.to_json, :status => :created }
      else
        format.json  { render :json => vote.errors.to_json, :status => :unprocessable_entity }
      end
    end
  end



end