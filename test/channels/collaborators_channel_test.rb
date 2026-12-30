require File.dirname(__FILE__) + '/../test_helper'

class CollaboratorsChannelTest < ActionCable::Channel::TestCase
  setup do
    Collaborators.instance_variable_set(:@store, nil)
    Rails.configuration.x.show_collaborators = true
    @board = retros(:one)
  end

  teardown { Rails.configuration.x.show_collaborators = false }

  # Opens the board in another tab, of the same person if given one.
  def open_tab(person = SecureRandom.hex(4), user: nil)
    stub_connection user: user, person: user ? "user-#{user.id}" : person
    subscribe id: @board.id, name: @board.name
    perform :who_is_here if subscription.confirmed?
    subscription
  end

  def told
    broadcasts("collaborators_#{@board.id}").map { |message| JSON.parse(message)["count"] }
  end

  def test_everyone_is_told_when_people_come_and_go
    open_tab
    second = open_tab
    assert_equal [1, 2], told
    second.unsubscribe_from_channel
    assert_equal [1, 2, 1], told
  end

  def test_two_tabs_of_one_browser_are_one_person
    open_tab("asha")
    tab = open_tab("asha")
    assert_equal({ "count" => 1 }, transmissions.last.except("turn"))
    tab.unsubscribe_from_channel
    assert_equal [1], told
  end

  def test_a_tab_that_goes_quiet_is_forgotten
    stays = open_tab
    open_tab
    travel 60.seconds
    stays.send(:still_here)
    travel 60.seconds
    stays.send(:still_here)
    assert_equal [1, 2, 1], told
  end

  def told_with_names
    broadcasts("collaborators_#{@board.id}_with_names").map { |message| JSON.parse(message) }
  end

  def test_people_who_are_logged_in_see_each_others_names
    ravi = User.create!(provider: "google_oauth2", uid: "ravi@example.com", name: "Ravi Kumar")
    open_tab(user: users(:asha))
    assert_equal({ "count" => 1, "names" => ["asha"], "you" => "asha" }, transmissions.last.except("turn"))
    open_tab(user: ravi)
    assert_equal({ "count" => 2, "names" => ["asha", "Ravi Kumar"] }, told_with_names.last.except("turn"))
    open_tab
    assert_equal({ "count" => 3, "names" => ["asha", "Ravi Kumar"] }, told_with_names.last.except("turn"))
  end

  def test_a_guest_is_only_ever_sent_a_number
    open_tab(user: users(:asha))
    guest = open_tab
    assert_equal [{ "count" => 2 }], transmissions.map { |sent| sent.except("turn") }
    assert_equal ["collaborators_#{@board.id}"], guest.streams
    assert(broadcasts("collaborators_#{@board.id}").all? { |message| JSON.parse(message).keys == ["count", "turn"] })
  end

  def test_each_message_has_a_higher_turn_than_the_one_before
    3.times { open_tab }
    turns = broadcasts("collaborators_#{@board.id}").map { |message| JSON.parse(message)["turn"] }
    assert_equal 3, turns.uniq.size
    assert_equal turns.sort, turns
  end

  def test_a_name_that_is_an_email_address_is_not_shown
    open_tab(user: User.create!(provider: "google_oauth2", uid: "x@example.com", name: "x@example.com"))
    assert_empty told_with_names.last["names"]
  end

  def test_the_names_change_even_when_the_count_does_not
    guest = open_tab
    open_tab(user: users(:asha))
    guest.unsubscribe_from_channel
    open_tab(user: User.create!(provider: "google_oauth2", uid: "ravi@example.com", name: "Ravi"))
    assert_equal ["asha", "Ravi"], told_with_names.last["names"]
  end

  def test_a_board_needs_its_name_as_well_as_its_id
    stub_connection user: nil, person: "x"
    subscribe id: @board.id, name: "a guess"
    assert subscription.rejected?
    assert_equal 0, Collaborators.new(@board.id).people.size
  end

  def test_boards_are_counted_apart
    open_tab
    assert_equal 0, Collaborators.new(@board.id + 1).people.size
  end

  def test_the_busiest_moment_of_the_day_is_kept
    tabs = 3.times.map { open_tab }
    tabs.each(&:unsubscribe_from_channel)
    assert_equal({ Date.current.iso8601 => 3 }, Collaborators.peaks)
  end

  # Redis being away must not make a browser ask again and again.
  def test_a_browser_is_refused_once_when_redis_is_away
    store = Object.new
    def store.add(*) = raise(Redis::CannotConnectError)
    Collaborators.instance_variable_set(:@store, store)
    open_tab
    assert subscription.rejected?
  ensure
    Collaborators.instance_variable_set(:@store, nil)
  end
end
