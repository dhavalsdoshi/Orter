require File.dirname(__FILE__) + '/../test_helper'

class DeleteBoardTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  # The host in config/omniauth.yml, where OmniAuth sends the callback.
  setup do
    host! "localhost:3000"
    Rails.cache.clear
    @board = retros(:one)
    @board.update!(:created_by => users(:asha))
    @board.users << users(:asha)
    @page = "/for/Sprint%2012/#{@board.id}"
  end

  # A row of every kind, on this board and on another one.
  def fill(board)
    section = board.sections.first
    section.show_as_checklist(true)
    [Point.create!(:section => section, :message => "Kept"), Point.create!(:section => section, :message => "Deleted")].each do |point|
      point.votes.create!
      point.complete(true)
    end.last.destroy
    board.former_names.create!(:name => "Old name")
    board.show_as_locked(true)
    board.users << User.create!(:provider => "google_oauth2", :uid => "#{board.id}@example.com", :name => "visitor")
  end

  def counts
    tables = ActiveRecord::Base.connection.tables - %w[users schema_migrations ar_internal_metadata]
    tables.sort.to_h { |table| [table, ActiveRecord::Base.connection.select_value("SELECT COUNT(*) FROM #{table}")] }
  end

  def test_everything_about_the_board_goes_and_other_boards_stay
    Retro.where.not(:id => [@board.id, retros(:two).id]).each(&:erase!)
    fill(retros(:two))
    others = counts.merge("points" => 1, "sections" => 1, "retros" => 1, "votes" => 2, "retros_users" => 1)
    fill(@board)
    assert_empty counts.select { |_, rows| rows.zero? }, "a new table: should deleting a board empty it too?"

    sign_in_as users(:asha)
    delete @page
    assert_redirected_to "http://localhost:3000/user/retros"
    follow_redirect!
    assert_select ".boardsClaimed", "“Sprint 12” has been deleted."
    assert_equal others, counts
    assert_raises(ActiveRecord::RecordNotFound) { get @page }
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/Old%20name/#{@board.id}" }
  end

  def test_nobody_else_can_delete_it
    before = counts
    delete @page
    assert_response :forbidden
    sign_in_as User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
    delete @page
    assert_response :forbidden
    @board.update!(:created_by => nil)
    sign_in_as users(:asha)
    delete @page
    assert_response :forbidden
    assert_equal before, counts
  end

  def test_an_id_alone_or_a_forged_request_deletes_nothing
    sign_in_as users(:asha)
    assert_raises(ActiveRecord::RecordNotFound) { delete "/for/guess/#{@board.id}" }
    assert_raises(ActionController::RoutingError) { delete "/retros/#{@board.id}" }
    ActionController::Base.allow_forgery_protection = true
    delete @page
    assert_response :forbidden
    assert Retro.exists?(@board.id)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  # Pages that have the board open ask under any name it has had, and their answers are kept for a while.
  def test_open_pages_lose_it_at_once
    store, Rails.cache = Rails.cache, ActiveSupport::Cache::MemoryStore.new
    Rails.configuration.x.live_updates = true
    sign_in_as users(:asha)
    @board.edit(:name => "Sprint 13")
    lists = ["Sprint%2012", "Sprint%2013"].map { |name| "/retros/#{name}/#{@board.id}/points.json" }
    lists.each { |list| get list }
    delete "/for/Sprint%2013/#{@board.id}"
    lists.each { |list| assert_raises(ActiveRecord::RecordNotFound) { get list } }
    assert_equal({ "deleted" => true }, JSON.parse(broadcasts("board_#{@board.id}").last)["board"])
  ensure
    Rails.cache = store
    Rails.configuration.x.live_updates = false
  end

  def test_it_deletes_more_stickies_than_fit_in_one_step
    Point.insert_all(Array.new(1001) { { :section_id => sections(:went_well).id, :message => "x", :created_at => Time.now, :updated_at => Time.now } })
    Vote.insert_all(@board.points.ids.map { |id| { :point_id => id, :created_at => Time.now, :updated_at => Time.now } })
    @board.erase!
    assert_equal [0, 0], [Point.count, Vote.count]
  end

  def test_my_boardz_shows_which_boards_are_theirs
    users(:asha).retros << retros(:two)
    sign_in_as users(:asha)
    get "/user/retros"
    assert_select "main li", 2
    assert_select "main li", :text => /Sprint 12\s+Owner/, :count => 1
    assert_select "main li", :text => "Another board", :count => 1
    assert_select ".navPanel .redirectToBoard", :text => /Sprint 12\s+Owner/, :count => 1
    assert_select ".navPanel .ownerBadge", 1
    get "/for/Another%20board/#{retros(:two).id}"
    assert_select ".boardTitleRow .ownerBadge", 0
    get @page
    assert_select ".boardTitleRow .ownerBadge", "Owner"
  end
end
