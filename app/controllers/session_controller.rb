class SessionController < ApplicationController
  def create
    auth = request.env["omniauth.auth"]
    user = User.find_by_uid(auth.info["email"]) || User.create_with_omniauth(auth)
    session[:user_id] = user.id
    claimed = claim_guest_boards(user)
    flash[:boards_claimed] = claimed if claimed.positive?
    redirect_to return_url, :notice => "Signed in!"
  end

  # Google turned the login down, the person cancelled it, or it didn't start in this browser.
  def failure
    redirect_to return_url, :flash => { :error => "You're not logged in. Please try logging in again." }
  end

  def destroy
    session[:user_id] = nil
    redirect_back :fallback_location => root_url, :allow_other_host => false, :notice => "Signed out!"
  end

  private

  # OmniAuth records the page the visitor signed in from. Only follow it on this site.
  def return_url
    origin = request.env["omniauth.origin"] || params[:origin]
    origin.present? && URI.parse(origin).host == request.host ? origin : root_url
  rescue URI::InvalidURIError
    root_url
  end
end
