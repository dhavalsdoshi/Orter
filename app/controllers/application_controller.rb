class ApplicationController < ActionController::Base
  include GuestBoards

  helper :all # include all helpers, all the time

  # The board pages and the JSON API send no CSRF token, so a request without one
  # runs with an empty session instead of being rejected.
  protect_from_forgery with: :null_session

  def current_user
    @user ||= User.find session[:user_id] if session[:user_id]
  end
end
