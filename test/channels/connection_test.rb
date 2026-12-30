require File.dirname(__FILE__) + '/../test_helper'

class ConnectionTest < ActionCable::Connection::TestCase
  tests ApplicationCable::Connection

  def open_with(session)
    cookies.encrypted[Rails.application.config.session_options[:key]] = { value: session }
    connect
    connection
  end

  def test_someone_logged_in_is_known_from_the_login_cookie
    open_with("session_id" => "a", "user_id" => users(:asha).id)
    assert_equal users(:asha), connection.user
    assert_equal "user-#{users(:asha).id}", connection.person
  end

  def test_a_guest_is_the_same_person_in_every_tab_and_has_no_user
    first = open_with("session_id" => "a").person
    assert_nil connection.user
    assert_equal first, open_with("session_id" => "a").person
    assert_not_equal first, open_with("session_id" => "b").person
  end

  def test_an_id_that_was_not_signed_by_the_site_is_ignored
    cookies[Rails.application.config.session_options[:key]] = { "user_id" => users(:asha).id }.to_json
    connect
    assert_nil connection.user
  end
end
