class RetrosController < ApplicationController
  layout 'site'
  skip_forgery_protection only: :remove_from_my_board
  before_action :find_own_board, only: [:update, :lock, :unlock, :destroy]

  def new
    @user = current_user
  end

  def create
    return refuse_sections if params[:numberOfSections].to_i > Retro::MAX_SECTIONS

    @retro = Retro.new({:name => CGI.escapeHTML(params[:name]), :description => CGI.escapeHTML(params[:description]), :terms_version_accepted => "v1" })

    params[:numberOfSections].to_i.times do |section_number|
      section_name = ("sectionname"+section_number.to_s)
      @retro.sections << Section.new({:name => CGI.escapeHTML(params[section_name])})
    end
    @retro.users = [current_user] if current_user
    @retro.created_by = current_user if current_user
    if request.media_type == "application/json" && @retro.save
      respond_to do |format|
        format.json{render :json => @retro.to_json(:include => {:sections => {:only => [:name, :id]}}, :except => [:created_at, :updated_at]) }
      end
      return
    end
    if verify_recaptcha(timeout: 60) && @retro.save
      remember_guest_board(@retro) unless current_user
      flash[:notice] = 'Retro was successfully created.'
      redirect_to retro_for_url(:id => @retro.id.to_s, :name => @retro.name)
    else
      @user = current_user
      flash[:error] = 'Error creating board. Please try again.'
      render :new
    end
  end

  def show
    # A wrong or old board address raises RecordNotFound, which Rails answers with the 404 page (or a 404 in JSON).
    @retrospective = Retro.includes(:sections => :checklist).find_by(id: params[:id], name: params[:name])
    if @retrospective.nil?
      @retrospective = Retro.at!(params[:id], params[:name])
      # The board has been renamed since this link was shared.
      return redirect_to board_address(@retrospective) if request.format.html?
    end
    add_current_user(@retrospective)
    @can_edit = @retrospective.editable_by?(current_user)
    # Made in this browser by someone who had not logged in: they can still become its owner.
    @can_claim = current_user.nil? && guest_board_ids.include?(@retrospective.id) && @retrospective.user_id.nil?
    @other_guest_boards = guest_boards.where.not(:id => @retrospective.id).count if @can_claim
    respond_to do |format|
      format.html{render :action => :show}
      format.json{render :json => @retrospective.to_json(:include => {:sections => {:only => [:name, :id]}}, :except => [:created_at, :updated_at]) }
    end
  end


  # Rename the board, rename its sections and add new ones.
  def update
    @retrospective.edit(**board_changes)
    redirect_to board_address(@retrospective), :status => :see_other
  rescue Retro::EditError => error
    flash[:error] = error.message
    redirect_to board_address(@retrospective.reload), :status => :see_other
  end

  # While a board is locked nobody can change it, its owner included. It can still be read, exported and deleted.
  def lock
    show_as_locked(true)
  end

  def unlock
    show_as_locked(false)
  end

  def destroy
    names = @retrospective.known_names
    @retrospective.erase!
    @retrospective.clear_points_cache(names)
    board_changes_by_this_request(@retrospective).tell_deleted
    flash[:board_deleted] = @retrospective.name
    redirect_to user_retros_url, :status => :see_other
  end

  def remove_from_my_board
    return head :unauthorized unless current_user

    # Never answer with the board's users: their records hold email addresses.
    current_user.retros.delete(current_user.retros.where(:id => params[:id]))
    head :no_content
  end

  def export
    board = Retro.at!(params[:id], params[:name])
    @retro = Retro.includes(:sections => [:checklist, { :points => [:votes, :completion] }]).find(board.id)
    filename = CGI.unescapeHTML(@retro.name)
    respond_to do |format|
      format.pdf { send_data RetroPdf.new(@retro).render, :type => :pdf, :filename => "#{filename}.pdf" }
      format.xlsx { send_data RetroSpreadsheet.new(@retro).render, :type => :xlsx, :filename => "#{filename}.xlsx" }
      # The address of the Excel export before it became a real workbook.
      format.xls { redirect_to export_path(:id => @retro.id, :name => @retro.name, :format => "xlsx") }
    end
  end

  private

  def find_own_board
    @retrospective = Retro.at!(params[:id], params[:name])
    refuse_owner_action unless @retrospective.editable_by?(current_user)
  end

  def show_as_locked(on)
    @retrospective.show_as_locked(on)
    @retrospective.clear_points_cache
    board_changes_by_this_request(@retrospective).tell_locked
    redirect_to board_address(@retrospective), :status => :see_other
  end

  def board_address(retro)
    retro_for_url(:id => retro.id, :name => retro.name)
  end

  def refuse_sections
    if request.media_type == "application/json"
      return render :json => { :error => Retro::TOO_MANY_SECTIONS }, :status => :unprocessable_entity
    end

    @user = current_user
    flash.now[:error] = Retro::TOO_MANY_SECTIONS
    render :new, :status => :unprocessable_entity
  end

  # Shows the board with the reason. A redirect would lose it: a request that arrives after logging out
  # has no session to carry a message in.
  def refuse_owner_action
    flash.now[:error] = "Only the person who created this board can do that. If that's you, log in and try again."
    render :show, :status => :forbidden
  end

  def board_changes
    board = params.expect(:board => [:name, { :sections => {} }, { :new_sections => [] }])
    { :name => board[:name], :section_names => board[:sections].to_h, :new_sections => board[:new_sections].to_a }
  end

  def add_current_user(retrospective)
    retrospective.users ||= []
    retrospective.users << current_user unless current_user.nil? or retrospective.users.include?(current_user)
  end
end
