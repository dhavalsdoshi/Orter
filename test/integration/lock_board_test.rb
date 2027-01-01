require File.dirname(__FILE__) + '/../test_helper'

class LockBoardTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  # The host in config/omniauth.yml, where OmniAuth sends the callback.
  setup do
    host! "localhost:3000"
    Rails.cache.clear
    @board = retros(:one)
    @board.update!(:created_by => users(:asha))
    @other = User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
    @page = "/for/Sprint%2012/#{@board.id}"
    @section = @board.sections.create!(:name => "Action Items")
    @point = points(:pairing)
    @api = "/api/retros/#{@board.id}/Sprint%2012/sections/#{@section.id}"
  end

  def locked?
    @board.reload.locked?
  end

  def everything
    [Point, Point::Deleted, Vote, Completion, Checklist, Section, Retro].map { |kind| kind.order(:id).map(&:attributes) }
  end

  def test_the_owner_locks_and_unlocks
    sign_in_as users(:asha)
    2.times do
      put "#{@page}/lock"
      assert_redirected_to "http://localhost:3000#{@page}"
      assert locked?
    end
    get @page
    assert_select "body.isLocked .lockNotice", /You locked this board/
    assert_select ".unlockBoardForm input[name=_method][value=delete]", 1
    delete "#{@page}/lock"
    assert_not locked?
    get @page
    assert_select "body.isLocked", 0
  end

  def test_nobody_else_can_lock_or_unlock
    put "#{@page}/lock"
    assert_response :forbidden
    sign_in_as @other
    put "#{@page}/lock"
    assert_response :forbidden
    assert_select ".lockBoardButton, .deleteBoardButton, .ownerBadge", 0
    assert_not locked?
    @board.show_as_locked(true)
    delete "#{@page}/lock"
    assert_response :forbidden
    assert locked?
    assert_select ".lockNotice", /until its owner unlocks it/
  end

  def test_a_board_without_an_owner_cannot_be_locked
    @board.update!(:created_by => nil)
    put "#{@page}/lock"
    sign_in_as users(:asha)
    put "#{@page}/lock"
    assert_response :forbidden
    assert_not locked?
  end

  def test_a_forged_request_from_another_site_changes_nothing
    sign_in_as users(:asha)
    ActionController::Base.allow_forgery_protection = true
    put "#{@page}/lock"
    assert_response :forbidden
    assert_not locked?
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  # Every way there is to change a board, tried by its owner.
  def test_a_locked_board_refuses_every_change
    sign_in_as users(:asha)
    Rails.configuration.x.restore_stickies = true
    gone = Point.create!(:section => @section, :message => "Gone").tap(&:destroy)
    @section.show_as_checklist(true)
    item = Point.create!(:section => @section, :message => "Item")
    @board.show_as_locked(true)
    before = everything

    {
      "add" => -> { post "#{@api}/points.json", :params => { :point => { :message => "New" } } },
      "edit" => -> { put "#{@api}/points/#{@point.id}.json", :params => { :point => { :message => "x", :oldmessage => @point.message } } },
      "edit at the old address" => -> { put "/points/#{@point.id}.json", :params => { :point => { :message => "x", :oldmessage => @point.message } } },
      "move" => -> { put "#{@api}/points/#{@point.id}.json", :params => { :point => { :section_id => @section.id, :oldmessage => @point.message } } },
      "merge" => -> { put "#{@api}/points/#{@point.id}.json", :params => { :point => { :message => "x", :oldmessage => @point.message, :merged_id => item.id, :merged_message => "Item" } } },
      "delete" => -> { delete "#{@api}/points/#{@point.id}.json", :params => { :message => @point.message } },
      "delete at the old address" => -> { get "/points/delete/#{@point.id}.json", :params => { :message => @point.message } },
      "vote" => -> { post "#{@api}/points/#{@point.id}/votes.json" },
      "tick" => -> { put "#{@api}/points/#{item.id}/done.json", :params => { :done => true } },
      "checklist" => -> { put "#{@api}/checklist.json", :params => { :on => false } },
      "restore" => -> { post "#{@page}/deleted/#{gone.id}/restore" }
    }.each do |name, change|
      change.call
      assert_response :locked, name
      assert_equal before, everything, name
    end

    patch @page, :params => { :board => { :name => "Renamed", :sections => {}, :new_sections => ["More"] } }
    assert_equal before, everything
    follow_redirect!
    assert_select ".boardAlert", /This board is locked/
    assert_select ".editError", 0
  ensure
    Rails.configuration.x.restore_stickies = false
  end

  def test_a_locked_board_can_still_be_read_and_exported
    @board.show_as_locked(true)
    get @page
    assert_response :success
    get "/retros/export/#{@board.id}/Sprint%2012.pdf"
    assert_response :success
    get "/retros/Sprint%2012/#{@board.id}/points.json"
    assert_equal 2, response.parsed_body.size
  end

  # Open pages ask for the stickies, and learn from the same answer whether the board is locked.
  def test_open_pages_hear_about_it
    store, Rails.cache = Rails.cache, ActiveSupport::Cache::MemoryStore.new
    sign_in_as users(:asha)
    heard = -> { get("/retros/Sprint%2012/#{@board.id}/points.json"); response.headers["X-Board-Locked"] }
    assert_equal "false", heard.call
    put "#{@page}/lock"
    assert_equal "true", heard.call
    delete "#{@page}/lock"
    assert_equal "false", heard.call
  ensure
    Rails.cache = store
  end

  def test_live_pages_are_told_at_once
    Rails.configuration.x.live_updates = true
    sign_in_as users(:asha)
    put "#{@page}/lock"
    delete "#{@page}/lock"
    told = broadcasts("board_#{@board.id}").map { |message| JSON.parse(message)["board"] }
    assert_equal [{ "locked" => true }, { "locked" => false }], told
  ensure
    Rails.configuration.x.live_updates = false
  end
end
