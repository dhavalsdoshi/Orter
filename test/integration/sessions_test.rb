require File.dirname(__FILE__) + '/../test_helper'

class SessionsTest < ActionDispatch::IntegrationTest
  # The host in config/initializers/omniauth.rb, where OmniAuth sends the callback.
  setup { host! "localhost:3000" }

  def test_signing_in_creates_the_user_once
    newcomer = User.new(:uid => "new@example.com", :name => "new")
    assert_difference("User.count", 1) { 2.times { sign_in_as newcomer } }
    get "/"
    assert_select ".siteNav", /Welcome\s+New/
  end

  def test_signing_in_returns_to_the_board
    board = "http://localhost:3000/for/Sprint%2012/#{retros(:one).id}"
    start_sign_in_from board
    assert_redirected_to board
  end

  def test_signing_in_never_redirects_to_another_site
    start_sign_in_from "http://evil.example.org/"
    assert_redirected_to "http://localhost:3000/"
  end

  # OmniAuth 2 only starts a sign-in from a POST, so the menu has to render a form.
  def test_login_is_a_form_post
    get "/"
    assert_select ".siteNav form[method=post][action=?]", "/auth/google_oauth2"
    get "/signin"
    assert_redirected_to "/"
  end

  def test_signing_out
    sign_in_as users(:asha)
    get "/signout"
    assert_response :redirect
    get "/"
    assert_select ".siteNav", :text => /Welcome/, :count => 0
  end

  def test_opened_boards_are_remembered_and_can_be_removed
    sign_in_as users(:asha)
    get "/for/Sprint%2012/#{retros(:one).id}"
    assert_equal [retros(:one)], users(:asha).retros.to_a
    get "/"
    assert_select "a.redirectToBoard", "Sprint 12"

    post "/retros/#{retros(:one).id}/remove_from_my_board.json"
    assert_response :no_content
    assert_empty users(:asha).retros.reload
  end

  def test_removing_a_board_touches_only_your_own_list_and_shows_nobody_elses_details
    other = User.create!(:provider => "google_oauth2", :uid => "other@example.com", :name => "other")
    other.retros << retros(:one)
    post "/retros/#{retros(:one).id}/remove_from_my_board.json"
    assert_response :unauthorized
    sign_in_as users(:asha)
    post "/retros/#{retros(:one).id}/remove_from_my_board.json"
    assert_empty response.body
    assert_equal [retros(:one)], other.retros.reload.to_a
  end

  # Without test mode, so that OmniAuth's own check runs.
  def test_a_login_that_did_not_start_in_this_browser_is_refused
    OmniAuth.config.test_mode = false
    post "/auth/google_oauth2"
    assert_match "state=", response.location
    get "/auth/google_oauth2/callback", :params => { :code => "x", :state => "someone-elses" }
    assert_match "message=csrf_detected", response.location
    follow_redirect!
    assert_redirected_to "/"
    follow_redirect!
    assert_select ".error", /not logged in/
    assert_select ".siteNav", :text => /Welcome/, :count => 0
  ensure
    OmniAuth.config.test_mode = true
  end

  def test_a_failed_login_returns_to_the_board_but_never_to_another_site
    board = "http://localhost:3000/for/Sprint%2012/#{retros(:one).id}"
    get "/auth/failure", :params => { :origin => board }
    assert_redirected_to board
    get "/auth/failure", :params => { :origin => "http://evil.example.org/" }
    assert_redirected_to "http://localhost:3000/"
  end

  def test_www_goes_to_the_main_address
    host! "www.ideaboardz.com"
    get "/for/Sprint%2012/1?a=b"
    assert_redirected_to "http://ideaboardz.com/for/Sprint%2012/1?a=b"
    get "/"
    assert_redirected_to "http://ideaboardz.com/"
    get "/retros/Sprint%2012/#{retros(:one).id}/points.json", :xhr => true
    assert_response :success
  end

  private

  def start_sign_in_from(page)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      :provider => "google_oauth2", :info => { :email => "asha@example.com", :name => "asha" }
    )
    post "/auth/google_oauth2", :headers => { "Referer" => page }
    follow_redirect!
  end
end
