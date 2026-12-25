class PagesController < ApplicationController
  def show
    render :action => params[:name], :layout => 'simple_board'
  end
end
