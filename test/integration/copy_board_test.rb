require File.dirname(__FILE__) + '/../test_helper'

class CopyBoardTest < ActionDispatch::IntegrationTest
  # The host in config/omniauth.yml, where OmniAuth sends the callback.
  setup do
    host! "localhost:3000"
    @board = Retro.create!(:name => "R&amp;D retro", :description => "Q1 &lt;plan&gt;")
    @good = @board.sections.create!(:name => "Good &amp; great")
    @actions = @board.sections.create!(:name => "Action Items")
    @good.points.create!(:message => "Stays behind").votes.create!
    @open = %w[First Second &lt;Third&gt;].map { |message| @actions.points.create!(:message => message) }
    @done = @actions.points.create!(:message => "Done already")
    @done.complete(true)
    @open.first.votes.create!
    @actions.show_as_checklist(true)
  end


  def page
    "/for/#{ERB::Util.url_encode(@board.name)}/#{@board.id}/copy"
  end

  def copy(with: true, at: page, **typed)
    post at, :params => { :name => "Next one", :description => "", **({ :with_open_actions => "1" } if with), **typed }
    Retro.order(:id).last
  end

  def contents(board)
    board.sections.order(:id).map { |section| [section.name, section.checklist?, section.points.order(:id).map { |point| [point.message, point.done, point.votes_count] }] }
  end

  def test_the_board_links_to_it_for_everyone
    get "/for/#{ERB::Util.url_encode(@board.name)}/#{@board.id}"
    get css_select("a.copyBoardLink").sole["href"]
    assert_response :success
    assert_select ".copyIntro a", "R&D retro"
    get "/"
    assert_select ".copyBoardLink", 0
  end

  def test_the_page_shows_what_will_be_copied
    get page
    assert_response :success
    assert_select "#name[value=?]", "R&D retro (copy)"
    assert_select "#description[value=?]", "Q1 <plan>"
    assert_equal ["Good & great", "Action Items"], css_select(".copySections li").map(&:text)
    assert_select ".copyActions", /Bring 3 open actions along/
    assert_select ".copyActions input[checked]", 1
    assert_select "meta[name=robots][content*=noindex]", 1
  end

  def test_the_choice_is_only_there_when_something_is_open
    @open.each { |point| point.complete(true) }
    get page
    assert_select ".copyActions", 0
    assert_select ".copyHint", /none to bring along/
    @actions.show_as_checklist(false)
    get page
    assert_select ".copyActions", 0
    assert_select ".copyHint", /make its last section a checklist/
  end

  def test_a_copy_brings_sections_and_open_actions
    before = contents(@board)
    copied = nil
    assert_difference("Retro.count", 1) { copied = copy(:name => " Q2 <retro> ", :description => "a & b") }
    assert_redirected_to retro_for_url(:id => copied.id, :name => "Q2 &lt;retro&gt;")
    assert_equal ["Q2 &lt;retro&gt;", "a &amp; b", "v1"], [copied.name, copied.description, copied.terms_version_accepted]
    assert_equal [["Good &amp; great", false, []],
                  ["Action Items", true, [["First", false, 0], ["Second", false, 0], ["&lt;Third&gt;", false, 0]]]], contents(copied)
    assert_equal before, contents(@board.reload)
    follow_redirect!
    assert_select "h1", "Q2 <retro>"
    assert_select ".section.isChecklist", 1
  end

  def test_a_copy_without_open_actions_has_only_the_sections
    assert_equal [["Good &amp; great", false, []], ["Action Items", true, []]], contents(copy(:with => false))
  end

  def test_plain_stickies_and_deleted_items_never_come_along
    @open.first.destroy
    assert_equal ["Second", "&lt;Third&gt;"], copy.points.order(:id).map(&:message)
    @actions.show_as_checklist(false)
    assert_empty copy.points
  end

  def test_many_open_actions_keep_their_order
    @actions.points.delete_all
    names = (1..1201).map { |number| "Item #{number}" }
    @actions.add_stickies(names)
    assert_equal names, copy.points.order(:id).map(&:message)
  end

  def test_the_copy_belongs_to_whoever_makes_it
    ben = User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
    @board.update!(:created_by => ben, :users => [ben])
    sign_in_as users(:asha)
    copied = copy
    assert_equal [users(:asha), [users(:asha)]], [copied.created_by, copied.users.to_a]
    assert_equal ben, @board.reload.created_by
  end

  def test_a_guest_can_own_the_copy_later
    copied = copy
    assert_nil copied.created_by
    follow_redirect!
    assert_select ".ownBoard", /You made this board/
  end

  def test_what_cannot_be_saved_changes_nothing_and_keeps_what_was_typed
    { "v1.2" => /dot/, " " => /needs a name/, "x" * 300 => /too long/ }.each do |name, message|
      assert_no_difference(["Retro.count", "Section.count", "Point.count"]) { copy(:with => false, :name => name, :description => "Kept") }
      assert_response :unprocessable_entity
      assert_select ".copyError", message
      assert_select "#name[value=?]", name
      assert_select "#description[value=?]", "Kept"
      assert_select ".copyActions input[checked]", 0
    end
    11.times { |number| @board.sections.create!(:name => "s#{number}") }
    assert_no_difference("Retro.count") { copy }
    assert_select ".copyError", /up to 12 sections/
  end

  def test_it_needs_the_robot_check
    original = Recaptcha.configuration.skip_verify_env
    Recaptcha.configuration.skip_verify_env = []
    assert_no_difference("Retro.count") { copy }
    assert_select ".copyError", /not a robot/
    assert_select ".captcha[data-needed]", 1
  ensure
    Recaptcha.configuration.skip_verify_env = original
  end

  def test_it_needs_the_boards_name_and_follows_old_ones
    ["/for/guess/#{@board.id}/copy", "/for/x/0/copy"].each do |wrong|
      assert_raises(ActiveRecord::RecordNotFound) { get wrong }
      assert_raises(ActiveRecord::RecordNotFound) { copy :at => wrong }
    end
    old = page
    @board.edit(:name => "Renamed")
    get old
    assert_select "#name[value=?]", "Renamed (copy)"
  end
end
