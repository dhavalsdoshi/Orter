require File.dirname(__FILE__) + '/../test_helper'

class DeletedStickiesTest < ActionDispatch::IntegrationTest
  # The host in config/omniauth.yml, where OmniAuth sends the callback.
  setup do
    Rails.configuration.x.restore_stickies = true
    host! "localhost:3000"
    @board = retros(:one)
    @board.update!(:created_by => users(:asha))
    @point = points(:pairing)
    @point.destroy
    @list = "/for/Sprint%2012/#{@board.id}/deleted"
  end

  teardown { Rails.configuration.x.restore_stickies = false }

  def restore(point = @point, list: @list)
    post "#{list}/#{point.id}/restore"
  end

  def test_the_owner_sees_and_restores_a_sticky_with_its_votes
    sign_in_as users(:asha)
    get "/for/Sprint%2012/#{@board.id}"
    assert_select ".deletedStickiesButton", 1
    get @list
    assert_select ".deletedSticky", 1
    assert_select ".deletedText", "Pairing helped"
    assert_select ".deletedFoot", /Went Well, 1 vote/

    restore
    assert_response :success
    assert_equal [@point.id, "Pairing helped", @point.section_id, 1], response.parsed_body.values_at("id", "message", "section_id", "votes_count")
    assert Point.exists?(@point.id)
    get @list
    assert_select ".deletedSticky", 0
  end

  def test_nothing_shows_while_the_feature_is_off
    Rails.configuration.x.restore_stickies = false
    sign_in_as users(:asha)
    get "/for/Sprint%2012/#{@board.id}"
    assert_select ".editBoardButton", 1
    assert_select ".deletedStickiesButton, .deletedDialog", 0
    assert_raises(ActionController::RoutingError) { get @list }
    assert_raises(ActionController::RoutingError) { restore }
    assert_not Point.exists?(@point.id)
    get "/signout"
    ["/", "/page/faq"].each do |page|
      get page
      assert_match(/add sections, lock (it|them) or delete \1 later/, response.body)
      assert_no_match(/restore/i, response.body)
    end
  end

  def test_the_prompts_mention_restoring_while_it_is_on
    ["/", "/page/faq"].each do |page|
      get page
      assert_match(/add sections, restore deleted stickies, lock (it|them) or delete \1 later/, response.body)
    end
  end

  def test_nobody_else_can_see_or_restore
    page = "/for/Sprint%2012/#{@board.id}"
    ben = User.create!(:provider => "google_oauth2", :uid => "ben@example.com", :name => "ben")
    [nil, ben].each do |person|
      sign_in_as person if person
      get page
      assert_select ".deletedStickiesButton, .deletedDialog", 0
      get @list
      assert_response :forbidden
      assert_empty response.body
      restore
      assert_response :forbidden
    end
    assert_not Point.exists?(@point.id)
  end

  def test_an_owner_cannot_reach_another_boards_stickies
    other = Point.create!(:message => "Private", :section => sections(:elsewhere))
    other.destroy
    sign_in_as users(:asha)
    get @list
    assert_no_match(/Private/, response.body)
    assert_raises(ActiveRecord::RecordNotFound) { restore other }
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/guess/#{@board.id}/deleted" }
  end

  def test_restoring_twice_is_harmless
    sign_in_as users(:asha)
    restore
    assert_raises(ActiveRecord::RecordNotFound) { restore }
    assert_equal 1, Point.where(:id => @point.id).count
  end

  def test_a_forged_request_restores_nothing
    sign_in_as users(:asha)
    ActionController::Base.allow_forgery_protection = true
    restore
    assert_response :forbidden
    assert_not Point.exists?(@point.id)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  def test_the_list_comes_in_pages_newest_first
    sign_in_as users(:asha)
    60.times { |number| Point.create!(:message => "Note #{number}", :section => sections(:went_well)).destroy }
    Point::Deleted.where(:id => @point.id).update_all(:deleted_at => 1.year.ago)
    get @list
    assert_select ".deletedSticky", 50
    assert_select ".deletedMore", 1
    get @list, :params => { :shown => 50 }
    assert_select ".deletedSticky", 11
    assert_select ".deletedSticky:last-of-type .deletedText", "Pairing helped"
    assert_select ".deletedMore", 0
  end

  def test_text_is_shown_as_text
    Point.create!(:message => "&lt;b&gt;hi&lt;/b&gt;<script>alert(1)</script>\n---------------\nsecond", :section => sections(:went_well)).destroy
    sign_in_as users(:asha)
    get @list
    assert_select ".deletedText script, .deletedText b", 0
    assert_select ".deletedText", "<b>hi</b><script>alert(1)</script> second"
  end
end
