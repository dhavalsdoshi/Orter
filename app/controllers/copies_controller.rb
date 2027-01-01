# Starts a new board from an existing one. Anyone with the board's address can, as they could already type its sections
# into the create form. The copy belongs to whoever makes it, never to the owner of the board it came from.
class CopiesController < ApplicationController
  layout "site"
  before_action :find_source

  def new
    @name = "#{CGI.unescapeHTML(@source.name.to_s)} (copy)"
    @description = CGI.unescapeHTML(@source.description.to_s)
    @with_open_actions = true
  end

  # Takes the same "I'm not a robot" tick as creating a board.
  def create
    @name, @description = params[:name].to_s, params[:description].to_s
    @with_open_actions = params[:with_open_actions] == "1"
    return refuse("Please tick “I’m not a robot” and try again.") unless verify_recaptcha(:timeout => 60)

    board = @source.copy(:name => @name, :description => @description, :owner => current_user, :with_open_actions => @with_open_actions)
    remember_guest_board(board) unless current_user
    redirect_to retro_for_url(:id => board.id, :name => board.name), :status => :see_other
  rescue Retro::EditError => error
    refuse(error.message)
  end

  private

  def find_source
    @user = current_user
    @source = Retro.at!(params[:id], params[:board_name])
    @sections = @source.sections.includes(:checklist).order(:id).to_a
    @open_actions = @sections.sum { |section| section.open_items.count }
  end

  # Shows the form again with the reason and what was typed.
  def refuse(message)
    @error = message
    render :new, :status => :unprocessable_entity
  end
end
