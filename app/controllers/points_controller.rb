class PointsController < ApplicationController
  around_action :only_while_unlocked, :only => [:create, :update, :destroy]

  def index_for_retro
    respond_to do |format|
      format.json do
        board = board_as_it_is(params)
        # What else the page needs goes in headers, because the list of stickies has other readers.
        response.headers["X-Checklists"] = board[:checklists].join(",")
        response.headers["X-Board-Locked"] = (board[:locked] == true).to_s
        render :json => board[:points]
      end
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
            stickies_changed(point.section.retro, point.id)
            format.json { render :json => point.to_json(:methods => Point::SHOWN), :status => :created, :location => point }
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
    return merge_into(point) if params[:point].key?(:merged_id)
    params[:point].delete(:oldmessage)
    #point_params = params[:point]
    #point_params[:message] = CGI.escapeHTML(point_params[:message])
    if point.update(point_params)
      stickies_changed(point.section.retro, point.id)
      head :ok
    else
      render :json => point.errors.to_json, :status => :unprocessable_entity
    end
  end

  def destroy
    point = point_still_saying(params[:message])
    return head :unprocessable_entity if point.nil?
    point.destroy
    stickies_changed(point.section.retro, point.id)
    respond_to do |format|
      format.json { head :ok }
    end
  end


  private

  # A sticky or board that isn't there is turned down by the action itself.
  def only_while_unlocked(&change)
    board = action_name == "create" ? Retro.at(params[:retro_id], params[:retro_name]) : Point.find_by(:id => params[:id])&.section&.retro
    board ? while_unlocked(board, &change) : change.call
  end

  # The sticky, if it still says what the person saw, so that nobody overwrites a change they haven't seen.
  # Blank space at the ends and the kind of line break don't count: browsers change both.
  def point_still_saying(seen, id = params[:id])
    point = Point.find_by(:id => id)
    point if point && tidy(point.message) == tidy(seen)
  end

  def tidy(text)
    text.to_s.gsub(/\r\n?/, "\n").gsub(/\A[[:space:]\u{FEFF}]+|[[:space:]\u{FEFF}]+\z/, "")
  end

  def merge_into(point)
    other = point_still_saying(params[:point][:merged_message], params[:point][:merged_id])
    unless other && other != point && other.section.retro_id == point.section.retro_id
      return head :unprocessable_entity
    end

    point.merge!(other, params[:point][:message].to_s)
    stickies_changed(point.section.retro, point.id, other.id)
    head :ok
  end

  def board_as_it_is(params)
    retro_id = params[:retro_id]
    retro_name = params[:retro_name]
    Rails.cache.fetch(Retro.points_cache_key(retro_id, retro_name), expires_in: 10.minutes) do
      board = Retro.at!(retro_id, retro_name)
      { :locked => board.locked?, :points => board.points.includes(:completion).to_json(:methods => Point::SHOWN), :checklists => board.checklist_ids }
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
