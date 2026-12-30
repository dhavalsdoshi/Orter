require File.dirname(__FILE__) + '/../test_helper'

class GuestBoardsTest < ActionDispatch::IntegrationTest
  # The host in config/initializers/omniauth.rb, where OmniAuth sends the callback.
  setup { host! "localhost:3000" }

  def create_board(name)
    post "/retros", :params => { :name => name, :description => "d", :numberOfSections => "1", :sectionname0 => "Good" }
    Retro.order(:id).last
  end

  def board_page(board)
    get "/for/#{ERB::Util.url_encode(board.name)}/#{board.id}"
  end

  # Logs in the way a visitor does, with the button on the page.
  def press_login(user)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      :provider => "google_oauth2", :info => { :email => user.uid, :name => user.name }
    )
    post "/auth/google_oauth2"
    follow_redirect!
  end

  def test_logging_in_makes_every_guest_board_in_the_browser_theirs
    boards = %w[First Second Third].map { |name| create_board(name) }
    assert_equal [nil], boards.map(&:user_id).uniq
    press_login users(:asha)
    assert_equal [users(:asha)], boards.map { |board| board.reload.created_by }.uniq
    assert_equal boards.sort_by(&:id), users(:asha).retros.sort_by(&:id)

    follow_redirect!
    assert_select ".boardsClaimed", /You now own the 3 boards/
    board_page boards.first
    assert_select ".editBoardButton", 1
    assert_select ".boardsClaimed, .ownBoard", 0
  end

  def test_only_the_browser_that_made_the_board_is_asked
    create_board "First"
    board = create_board("Second")
    board_page board
    assert_select ".ownBoard", /You made this board.*1 other board/m
    assert_select ".ownBoard form[method=post][action=?]", "/auth/google_oauth2"

    open_session do |someone_else|
      someone_else.host! "localhost:3000"
      someone_else.get "/for/Second/#{board.id}"
      someone_else.assert_select ".sectionTitle", "Good"
      someone_else.assert_select ".ownBoard", 0
    end
  end

  def test_a_logged_in_creator_owns_the_board_at_once
    sign_in_as users(:asha)
    board = create_board("Mine")
    assert_equal users(:asha), board.created_by
    get "/signout"
    board_page board
    assert_select ".ownBoard", 0
  end

  def test_a_board_that_already_has_an_owner_is_not_taken
    board = create_board("First")
    owner = User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
    board.update!(:created_by => owner)
    board_page board
    assert_select ".ownBoard", 0
    press_login users(:asha)
    assert_equal owner, board.reload.created_by
    follow_redirect!
    assert_select ".boardsClaimed", 0
  end

  def test_the_next_person_to_log_in_gets_nothing
    board = create_board("First")
    press_login users(:asha)
    get "/signout"
    press_login User.new(:uid => "ben@example.com", :name => "ben")
    assert_equal users(:asha), board.reload.created_by
  end

  # A link on another site can send someone straight to the end of a login, into an account that isn't theirs.
  def test_a_login_that_did_not_start_here_takes_no_boards
    board = create_board("First")
    sign_in_as users(:asha)
    assert_nil board.reload.user_id
    assert_empty users(:asha).retros
    get "/signout"
    press_login users(:asha)
    assert_equal users(:asha), board.reload.created_by
  end

  def test_an_edited_list_is_ignored
    cookies["guest_boards"] = [retros(:one).id].to_json
    press_login users(:asha)
    assert_nil retros(:one).reload.user_id
  end

  def test_the_list_works_across_www
    host! "www.ideaboardz.com"
    create_board "First"
    set = Array(response.headers["Set-Cookie"]).join("\n").lines.grep(/\Aguest_boards=/).first
    assert_match(/domain=\.?ideaboardz\.com/i, set)
    assert_match(/httponly/i, set)
    assert_match(/samesite=lax/i, set)
  end

  def test_the_list_keeps_the_latest_hundred
    100.times { |number| create_board("Board #{number}") }
    assert_operator cookies["guest_boards"].bytesize, :<, 3500
    first, latest = Retro.find_by!(:name => "Board 0"), create_board("Latest")
    press_login users(:asha)
    assert_nil first.reload.user_id
    assert_equal users(:asha), latest.reload.created_by
  end

  def test_guests_are_told_on_the_create_form
    get "/"
    assert_select "#create .ownBoard", /not logged in/i
    sign_in_as users(:asha)
    get "/"
    assert_select ".ownBoard", 0
  end
end
