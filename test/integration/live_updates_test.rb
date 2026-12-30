require File.dirname(__FILE__) + '/../test_helper'

class LiveUpdatesTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  setup do
    Rails.cache.clear
    Rails.configuration.x.live_updates = true
    @board = retros(:one)
    @section = @board.sections.first
    @path = "/api/retros/#{@board.id}/#{ERB::Util.url_encode(@board.name)}/sections/#{@section.id}/points"
  end

  teardown { Rails.configuration.x.live_updates = false }

  def add(message = "First")
    post "#{@path}.json", params: { point: { message: message } }, headers: { "X-Change-Request" => "abc123" }
    assert_response :created
    JSON.parse(response.body)
  end

  def changes
    broadcasts("board_#{@board.id}").map { |message| JSON.parse(message) }
  end

  def polled
    get "/retros/#{ERB::Util.url_encode(@board.name)}/#{@board.id}/points.json"
    JSON.parse(response.body)
  end

  def test_a_new_sticky_is_sent_as_the_list_has_it
    id = add["id"]
    assert_equal polled.find { |point| point["id"] == id }, changes.last["saved"]
    assert_equal "abc123", changes.last["request"]
  end

  # Stickies are anonymous: a change says nothing about who made it, or where from.
  def test_a_change_holds_only_the_sticky
    add
    assert_equal %w[request saved turn], changes.last.keys.sort
    assert_equal polled.first.keys.sort, changes.last["saved"].keys.sort
  end

  def test_a_made_up_request_id_is_left_out
    post "#{@path}.json", params: { point: { message: "x" } }, headers: { "X-Change-Request" => "<b>#{'a' * 500}" }
    assert_nil changes.last["request"]
  end

  def test_an_edit_a_vote_and_a_delete_are_sent
    id = add["id"]
    put "#{@path}/#{id}.json", params: { point: { message: "Second", oldmessage: "First" } }
    assert_equal "Second", changes.last["saved"]["message"]
    post "#{@path}/#{id}/votes.json"
    assert_equal 1, changes.last["saved"]["votes_count"]
    delete "#{@path}/#{id}.json", params: { message: "Second" }
    assert_equal id, changes.last["removed"]
    turns = changes.map { |change| change["turn"] }
    assert_equal turns.sort.uniq, turns
  end

  def test_a_merge_sends_the_joined_sticky_and_the_one_that_went
    kept, gone = add("A")["id"], add("B")["id"]
    put "#{@path}/#{kept}.json", params: { point: { message: "A B", oldmessage: "A", merged_id: gone, merged_message: "B" } }
    assert_response :ok
    assert_equal ["A B", gone], [changes[-2]["saved"]["message"], changes[-1]["removed"]]
  end

  def test_a_change_that_was_refused_is_not_sent
    id = add["id"]
    assert_no_broadcasts("board_#{@board.id}") do
      put "#{@path}/#{id}.json", params: { point: { message: "Second", oldmessage: "Something else" } }
    end
  end

  def test_nothing_is_sent_while_it_is_off
    Rails.configuration.x.live_updates = false
    assert_no_broadcasts("board_#{@board.id}") { add }
    get "/for/Sprint%2012/#{@board.id}"
    assert_select "meta[name=liveUpdates]", 0
    assert_select "script[src*=live]", 0
  end

  # The sticky matters more than telling others about it.
  def test_a_sticky_is_still_saved_when_redis_is_away
    store = Object.new
    def store.next_turn(*) = raise(Redis::CannotConnectError)
    Collaborators.instance_variable_set(:@store, store)
    id = add["id"]
    assert Point.exists?(id)
  ensure
    Collaborators.instance_variable_set(:@store, nil)
  end
end
