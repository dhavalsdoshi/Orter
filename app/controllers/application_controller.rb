class ApplicationController < ActionController::Base
  include GuestBoards

  helper :all # include all helpers, all the time

  # The board pages and the JSON API send no CSRF token, so a request without one
  # runs with an empty session instead of being rejected.
  protect_from_forgery with: :null_session

  def current_user
    @user ||= User.find session[:user_id] if session[:user_id]
  end

  private

  # After a change to a board's stickies: the next browser to ask gets the new list, and those with a live
  # connection are told.
  def stickies_changed(board, *point_ids)
    board.clear_points_cache
    BoardChanges.new(board.id, request_id: request.headers["X-Change-Request"]).tell(*point_ids)
  end
end
