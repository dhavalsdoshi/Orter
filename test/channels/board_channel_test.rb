require File.dirname(__FILE__) + '/../test_helper'

class BoardChannelTest < ActionCable::Channel::TestCase
  setup { Rails.configuration.x.live_updates = true }

  teardown { Rails.configuration.x.live_updates = false }

  def test_a_board_is_followed_by_its_id_and_name
    board = retros(:one)
    subscribe id: board.id, name: board.name
    assert_has_stream "board_#{board.id}"
  end

  def test_an_id_alone_is_not_enough
    subscribe id: retros(:one).id, name: "a guess"
    assert subscription.rejected?
  end

  def test_a_list_of_guesses_is_refused
    board = retros(:one)
    [{ id: [board.id, 5], name: board.name }, { id: board.id, name: [board.name, "Retro"] }, { id: { a: 1 }, name: board.name },
     { id: "#{board.id} or 1=1", name: board.name }, { id: board.id, name: nil }, {}].each do |guess|
      subscribe(**guess)
      assert subscription.rejected?, guess.inspect
    end
  end

  def test_one_connection_cannot_follow_board_after_board
    stub_connection
    connection.subscriptions.define_singleton_method(:identifiers) { %w[a b c] }
    subscribe id: retros(:one).id, name: retros(:one).name
    assert subscription.rejected?
  end

  def test_the_latest_change_is_told_once_however_often_it_is_asked
    subscribe id: retros(:one).id, name: retros(:one).name
    5.times { perform :latest }
    assert_equal 1, transmissions.size
    assert_equal ["latest"], transmissions.last.keys
  end

  def test_nobody_can_follow_a_board_while_it_is_off
    Rails.configuration.x.live_updates = false
    subscribe id: retros(:one).id, name: retros(:one).name
    assert subscription.rejected?
  end
end
