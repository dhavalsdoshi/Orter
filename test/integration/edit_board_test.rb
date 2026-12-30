require File.dirname(__FILE__) + '/../test_helper'

class EditBoardTest < ActionDispatch::IntegrationTest
  # The host in config/initializers/omniauth.rb, where OmniAuth sends the callback.
  setup do
    host! "localhost:3000"
    @board = retros(:one)
    @board.update!(:created_by => users(:asha))
    @other = User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
  end

  def edit(name: "Sprint 12", sections: {}, added: [], at: "Sprint%2012", id: @board.id)
    patch "/for/#{at}/#{id}", :params => { :board => { :name => name, :sections => sections, :new_sections => added } }
  end

  def titles
    @board.reload.sections.order(:id).map(&:name)
  end

  def assert_untouched
    assert_equal "Sprint 12", @board.reload.name
    assert_equal ["To Improve", "Went Well"], titles.sort
  end

  def test_only_the_creator_sees_the_button
    page = "/for/Sprint%2012/#{@board.id}"
    get page
    assert_select ".editBoardButton, .editBoardDialog", 0
    sign_in_as @other
    get page
    assert_select ".editBoardButton, .editBoardDialog", 0
    sign_in_as users(:asha)
    get page
    assert_select ".editBoardButton", 1
    assert_select ".editBoardDialog input[name='board[name]'][value=?]", "Sprint 12"
  end

  def test_the_creator_renames_the_board_and_sections_and_adds_new_ones
    sign_in_as users(:asha)
    edit :name => " R&D <retro> ", :sections => { sections(:went_well).id => "Pros & cons" }, :added => ["Shout-outs", " ", "Next: steps."]
    assert_redirected_to retro_for_url(:name => "R&amp;D &lt;retro&gt;", :id => @board.id)
    assert_equal "R&amp;D &lt;retro&gt;", @board.reload.name
    assert_equal ["Next: steps.", "Pros &amp; cons", "Shout-outs", "To Improve"], titles.sort
    follow_redirect!
    assert_select "h1", "R&D <retro>"
    assert_select "h2.sectionTitle", "Pros & cons"
  end

  def test_a_guest_cannot_edit
    edit :name => "Taken over", :sections => { sections(:went_well).id => "x" }, :added => ["y"]
    assert_response :forbidden
    assert_untouched
    assert_select ".boardAlert", /Only the person who created this board/
    assert_select ".editBoardButton", 0
  end

  def test_another_logged_in_person_cannot_edit
    sign_in_as @other
    get "/for/Sprint%2012/#{@board.id}"
    edit :name => "Taken over", :sections => { sections(:went_well).id => "x" }, :added => ["y"]
    assert_untouched
  end

  def test_nobody_can_edit_a_board_made_without_logging_in
    @board.update!(:created_by => nil)
    edit :name => "Taken over"
    sign_in_as users(:asha)
    edit :name => "Taken over"
    assert_untouched
  end

  def test_a_forged_request_from_another_site_changes_nothing
    sign_in_as users(:asha)
    ActionController::Base.allow_forgery_protection = true
    edit :name => "Taken over"
    assert_response :forbidden
    assert_select ".boardAlert", /log in and try again/
    assert_untouched
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  def test_an_id_without_the_right_name_gives_nothing_away
    assert_raises(ActiveRecord::RecordNotFound) { edit :at => "guess" }
    assert_raises(ActionController::RoutingError) { patch "/retros/#{@board.id}", :params => { :board => { :name => "x" } } }
  end

  def test_sections_of_another_board_stay_as_they_are
    sign_in_as users(:asha)
    edit :sections => { sections(:elsewhere).id => "Taken over" }
    assert_equal "Elsewhere", sections(:elsewhere).reload.name
  end

  def test_the_old_section_addresses_are_gone
    ["/api/retros/#{@board.id}/Sprint%2012/sections"].each do |path|
      assert_raises(ActionController::RoutingError) { post path, :params => { :section => { :name => "x" } } }
      assert_raises(ActionController::RoutingError) { put "/api/retros/#{@board.id}/Sprint%2012/section/#{sections(:went_well).id}", :params => { :name => "x" } }
    end
  end

  def test_a_change_that_cannot_be_saved_changes_nothing_and_says_why
    sign_in_as users(:asha)
    { { :name => "v1.2" } => /dot/, { :name => " " } => /needs a name/, { :name => "x" * 300 } => /too long/,
      { :name => "New", :sections => { sections(:went_well).id => "" } } => /Every section needs a name/,
      { :name => "New", :added => ["a"] * 11 } => /up to 12 sections/ }.each do |change, message|
      edit(**change)
      assert_untouched
      follow_redirect!
      assert_select ".editBoardDialog .editError", message
    end
    assert_empty @board.former_names
  end

  def test_old_links_keep_working_after_a_rename
    sign_in_as users(:asha)
    edit :name => "Sprint 13"
    edit :name => "Sprint 14", :at => "Sprint%2013"
    ["Sprint%2012", "Sprint%2013"].each do |old|
      get "/for/#{old}/#{@board.id}"
      assert_redirected_to "http://localhost:3000/for/Sprint%2014/#{@board.id}"
      get "/for/#{old}/#{@board.id}.json"
      assert_equal "Sprint 14", response.parsed_body["name"]
      get "/retros/#{old}/#{@board.id}/points.json"
      assert_response :success
      get "/retros/export/#{@board.id}/#{old}.pdf"
      assert_match(/filename="Sprint 14.pdf"/, response.headers["Content-Disposition"])
    end
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/Sprint%2015/#{@board.id}" }
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/Sprint%2012/#{retros(:two).id}" }
  end

  def test_a_board_can_take_an_earlier_name_again
    sign_in_as users(:asha)
    edit :name => "Sprint 13"
    edit :name => "Sprint 12", :at => "Sprint%2013"
    get "/for/Sprint%2012/#{@board.id}"
    assert_response :success
    get "/for/Sprint%2013/#{@board.id}"
    assert_redirected_to "http://localhost:3000/for/Sprint%2012/#{@board.id}"
  end

  # Someone who had the board open during the rename keeps asking under the old name.
  def test_open_pages_see_new_stickies_after_a_rename
    store, Rails.cache = Rails.cache, ActiveSupport::Cache::MemoryStore.new
    sign_in_as users(:asha)
    edit :name => "Sprint 13"
    count = -> { get("/retros/Sprint%2012/#{@board.id}/points.json"); response.parsed_body.size }
    before = count.call
    post "/api/retros/#{@board.id}/Sprint%2013/sections/#{sections(:went_well).id}/points.json", :params => { :point => { :message => "Late idea" } }
    assert_equal before + 1, count.call
  ensure
    Rails.cache = store
  end
end
