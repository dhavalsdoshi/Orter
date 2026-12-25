class PagesController < ApplicationController
  PAGES = %w[faq androidFaq].freeze

  # Only the pages that exist; any other name is a 404, not a missing-template error.
  def show
    raise ActionController::RoutingError, "No page named #{params[:name]}" unless PAGES.include?(params[:name])
    render :action => params[:name], :layout => 'simple_board'
  end
end
