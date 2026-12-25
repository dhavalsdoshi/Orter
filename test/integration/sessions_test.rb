require File.dirname(__FILE__) + '/../test_helper'

class SessionsTest < ActionDispatch::IntegrationTest
  # The host in config/omniauth.yml, where OmniAuth sends the callback.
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
    assert_response :success
    assert_empty users(:asha).retros.reload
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
