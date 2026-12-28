class PointsController < ApplicationController

  def index_for_retro
    respond_to do |format|
      format.json { render :json => points_json(params) }
    end
  end

  def create
    if section_on_this_board?
      if point_params[:message] = CGI.escapeHTML(point_params[:message])
        point = Point.new(point_params)
        point.section_id = params[:section_id]
        respond_to do |format|
          if point.save
            flash[:notice] = 'Point was successfully created.'
            delete_cache_for(point)
            format.json { render :json => point.to_json(:methods => :votes_count), :status => :created, :location => point }
          else
            format.json { render :json => point.errors, :status => :unprocessable_entity }
          end
        end
      end
    else
      respond_to do |format|
        format.json { render :json => {:error => "This section isn't on this board"}.to_json , :status => :unprocessable_entity }
      end
    end
  end

  def update
    point = point_still_saying(params[:point][:oldmessage])
    return head :unprocessable_entity if point.nil?
    return head :unprocessable_entity unless stays_on_its_board?(point)
    params[:point].delete(:oldmessage)
    #point_params = params[:point]
    #point_params[:message] = CGI.escapeHTML(point_params[:message])
    if point.update(point_params)
      delete_cache_for(point)
      head :ok
    else
      render :json => point.errors.to_json, :status => :unprocessable_entity
    end
  end

  def destroy
    point = point_still_saying(params[:message])
    return head :unprocessable_entity if point.nil?
    point.destroy
    delete_cache_for(point)
    respond_to do |format|
      format.json { head :ok }
    end
  end


  private

  # The sticky, if it still says what the person saw, so that nobody overwrites a change they haven't seen.
  # Blank space at the ends and the kind of line break don't count: browsers change both.
  def point_still_saying(seen)
    point = Point.find_by(:id => params[:id])
    point if point && tidy(point.message) == tidy(seen)
  end

  def tidy(text)
    text.to_s.gsub(/\r\n?/, "\n").gsub(/\A[[:space:]\u{FEFF}]+|[[:space:]\u{FEFF}]+\z/, "")
  end

  def delete_cache_for(point)
    point.section.retro.clear_points_cache
  end

  def points_json(params)
    retro_id = params[:retro_id]
    retro_name = params[:retro_name]
    Rails.cache.fetch(Retro.points_cache_key(retro_id, retro_name), expires_in: 10.minutes) do
      points = Retro.at!(retro_id, retro_name).points
      points.to_json(:methods => :votes_count)
    end
  end

  def point_params
    params.require(:point).permit(:section_id, :message)
  end

  # Ids run in order and are easy to guess, so a new sticky needs the board's name as well as its id,
  # as opening the board does.
  def section_on_this_board?
    board = Retro.at(params[:retro_id], params[:retro_name])
    board.present? && board.sections.exists?(:id => params[:section_id])
  end

  # A sticky moves between the sections of one board, never to another board.
  def stays_on_its_board?(point)
    return true unless point_params.key?(:section_id)

    Section.exists?(:id => point_params[:section_id], :retro_id => point.section.retro_id)
  end

  #def destroy
  #   point = Point.destroy(params[:id])
  #   respond_to do |format|
  #     format.json  { head :ok }
  #   end
  # end
end
