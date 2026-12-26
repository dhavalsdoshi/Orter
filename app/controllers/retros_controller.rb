class RetrosController < ApplicationController
  layout 'site'
  skip_forgery_protection only: :remove_from_my_board

  def new
    @user = current_user
  end

  def create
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
    @retrospective = Retro.where(id: params[:id], name: params[:name]).includes(:sections).take!
    add_current_user(@retrospective)
    respond_to do |format|
      format.html{render :action => :show}
      format.json{render :json => @retrospective.to_json(:include => {:sections => {:only => [:name, :id]}}, :except => [:created_at, :updated_at]) }
    end
  end


  def remove_from_my_board
    @retrospective = Retro.where(id: params[:id]).includes(:users).take
    remaining_users = @retrospective.users - [User.find(current_user.id)]
    @retrospective.users = remaining_users
    respond_to do |format|
      format.json{render json: @retrospective.users.to_json , status: :ok}
    end
  end

  def export
    @retro = Retro.includes(:sections => { :points => :votes }).find_by!(id: params[:id], name: params[:name])
    filename = CGI.unescapeHTML(@retro.name)
    respond_to do |format|
      format.pdf { send_data RetroPdf.new(@retro).render, :type => :pdf, :filename => "#{filename}.pdf" }
      format.xlsx { send_data RetroSpreadsheet.new(@retro).render, :type => :xlsx, :filename => "#{filename}.xlsx" }
      # The address of the Excel export before it became a real workbook.
      format.xls { redirect_to export_path(:id => @retro.id, :name => @retro.name, :format => "xlsx") }
    end
  end

  private
  def add_current_user(retrospective)
    retrospective.users ||= []
    retrospective.users << current_user unless current_user.nil? or retrospective.users.include?(current_user)
  end
end
