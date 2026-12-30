require File.dirname(__FILE__) + '/../test_helper'

class CollaboratorsPageTest < ActionDispatch::IntegrationTest
  teardown { Rails.configuration.x.show_collaborators = false }

  def open_board
    get "/for/Sprint%2012/#{retros(:one).id}"
    assert_response :success
  end

  def test_it_is_off_unless_switched_on
    open_board
    assert_select ".collaborators", 0
    assert_select "script[src*=live]", 0
    assert_raises(ActionController::RoutingError) { get "/cable" }
  end

  def test_a_board_has_room_for_the_count_when_it_is_on
    Rails.configuration.x.show_collaborators = true
    open_board
    assert_select "span.collaborators[hidden]", 1
    assert_select ".collaboratorNames", 0, "a guest has no list of names"
    assert_select "script[src*=live]", 1
    assert_select "meta[name=liveUpdates]", 0
    get "/privacy"
    assert_match "how many people are there", response.body
  end
end
