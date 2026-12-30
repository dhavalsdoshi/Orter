require File.dirname(__FILE__) + '/../test_helper'

class StickiesTest < ActionDispatch::IntegrationTest
  setup do
    Rails.cache.clear # a board's stickies are cached, and every test starts with the same board
    @section = sections(:went_well)
    @point = points(:pairing)
    @base = "/api/retros/#{retros(:one).id}/Sprint%2012/sections"
  end

  def test_list
    get "/retros/Sprint%2012/#{retros(:one).id}/points.json"
    assert_response :success
    votes = response.parsed_body.map { |p| [p["message"], p["votes_count"]] }.to_h
    assert_equal({ "Pairing helped" => 1, "Deploys & rollbacks" => 0 }, votes)
  end

  # section.js posts without a format, so the response format comes from the Accept header.
  def test_add
    assert_difference("@section.points.count", 1) do
      post "#{@base}/#{@section.id}/points", :params => { :point => { :message => "New idea" } },
           :headers => { "Accept" => "*/*", "X-Requested-With" => "XMLHttpRequest" }
    end
    assert_response :created
    assert_equal "New idea", response.parsed_body["message"]
    assert_equal 0, response.parsed_body["votes_count"]
  end

  def test_add_to_another_boards_section
    assert_no_difference("Point.count") do
      post "#{@base}/#{sections(:elsewhere).id}/points.json", :params => { :point => { :message => "x" } }
    end
    assert_response :unprocessable_entity
  end

  # Ids can be guessed, so adding takes the board's name too, current or former.
  def test_add_needs_the_boards_name
    params = { :point => { :message => "x" } }
    assert_no_difference("Point.count") do
      post "/api/retros/#{retros(:one).id}/Guess/sections/#{@section.id}/points.json", :params => params
      assert_response :unprocessable_entity
      post "/points.json", :params => params.merge(:retro_id => retros(:one).id, :section_id => @section.id)
      assert_response :unprocessable_entity
      post "/api/retros/0/Sprint%2012/sections/#{@section.id}/points.json", :params => params
      assert_response :unprocessable_entity
    end
    retros(:one).edit(:name => "Q&A <2027>")
    assert_difference("@section.points.count", 2) do
      post "#{@base}/#{@section.id}/points.json", :params => params
      post "/api/retros/#{retros(:one).id}/#{ERB::Util.url_encode(retros(:one).name)}/sections/#{@section.id}/points.json", :params => params
    end
  end

  def test_edit
    put "#{@base}/1/points/#{@point.id}", :params => { :point => { :message => "Edited", :oldmessage => "Pairing helped" } }
    assert_response :success
    assert_equal "Edited", @point.reload.message
  end

  def test_edit_with_a_stale_message
    put "#{@base}/1/points/#{@point.id}", :params => { :point => { :message => "Edited", :oldmessage => "Out of date" } }
    assert_response :unprocessable_entity
    assert_equal "Pairing helped", @point.reload.message
  end

  # A merge can leave a line break at either end of the text, and pages open in a browser send it trimmed.
  def test_edit_and_delete_when_only_the_blank_space_differs
    @point.update!(:message => "\r\n---------------\r\nPairing\n ")
    put "#{@base}/1/points/#{@point.id}",
        :params => { :point => { :message => "\nEdited\n", :oldmessage => "---------------\nPairing" } }
    assert_response :success
    assert_equal "\nEdited\n", @point.reload.message
    delete "#{@base}/1/points/#{@point.id}.json", :params => { :message => "Edited" }
    assert_response :success
    assert_not Point.exists?(@point.id)
  end

  def test_a_change_needs_the_text_the_person_saw
    put "#{@base}/1/points/#{@point.id}", :params => { :point => { :message => "Edited" } }
    assert_response :unprocessable_entity
    delete "#{@base}/1/points/#{@point.id}.json"
    assert_response :unprocessable_entity
    put "#{@base}/1/points/0", :params => { :point => { :message => "Edited", :oldmessage => "" } }
    assert_response :unprocessable_entity
    assert_equal "Pairing helped", @point.reload.message
  end

  def test_move_to_another_section
    put "#{@base}/1/points/#{@point.id}",
        :params => { :point => { :section_id => sections(:to_improve).id, :oldmessage => "Pairing helped" } }
    assert_response :success
    assert_equal sections(:to_improve), @point.reload.section
  end

  def test_a_sticky_cannot_move_to_another_board
    ["#{@base}/1/points/#{@point.id}", "/points/#{@point.id}"].each do |address|
      [sections(:elsewhere).id, 0, ""].each do |section_id|
        put address, :params => { :point => { :section_id => section_id, :message => "x", :oldmessage => "Pairing helped" } }
        assert_response :unprocessable_entity
      end
    end
    assert_equal [@section, "Pairing helped"], [@point.reload.section, @point.message]
  end

  def test_delete
    delete "#{@base}/1/points/#{@point.id}.json", :params => { :message => "Pairing helped" }
    assert_response :success
    assert_not Point.exists?(@point.id)
    assert Point::Deleted.exists?(@point.id)
  end

  def test_vote
    assert_difference("@point.votes.count", 1) { post "#{@base}/#{@section.id}/points/#{@point.id}/votes.json" }
    assert_response :created
  end

  def test_merging_keeps_every_vote
    other = points(:deploys)
    3.times { other.votes.create! }
    merge other, :merged_message => "Deploys & rollbacks"
    assert_response :success
    assert_equal ["Both", 4], [@point.reload.message, @point.votes_count]
    assert_not Point.exists?(other.id)
    get "/retros/Sprint%2012/#{retros(:one).id}/points.json"
    assert_equal [["Both", 4]], response.parsed_body.map { |p| [p["message"], p["votes_count"]] }
  end

  def test_a_refused_merge_changes_nothing
    stranger = Point.create!(:section => sections(:elsewhere), :message => "Elsewhere")
    assert_no_difference(["Point.count", "@point.votes.count"]) do
      merge points(:deploys), :merged_message => "Changed by someone else"
      assert_response :unprocessable_entity
      merge stranger, :merged_message => "Elsewhere"
      assert_response :unprocessable_entity
      merge @point, :merged_message => "Pairing helped"
      assert_response :unprocessable_entity
    end
    assert_equal "Pairing helped", @point.reload.message
  end

  def test_vote_needs_the_stickys_own_board
    vote = "sections/#{@section.id}/points/#{@point.id}/votes.json"
    assert_no_difference("Vote.count") do
      post "/api/retros/#{retros(:one).id}/Guess/#{vote}"
      assert_response :unprocessable_entity
      post "/api/retros/#{retros(:two).id}/Another%20board/#{vote}"
      assert_response :unprocessable_entity
      assert_raises(ActionController::RoutingError) { post "/points/#{@point.id}/votes.json" }
    end
    retros(:one).edit(:name => "Q&A <2027>")
    assert_difference("@point.votes.count", 2) do
      ["Sprint 12", retros(:one).name].each do |name|
        post "/api/retros/#{retros(:one).id}/#{ERB::Util.url_encode(name)}/#{vote}"
        assert_response :created
      end
    end
  end

  def test_vote_for_a_missing_point
    assert_no_difference("Vote.count") { post "#{@base}/#{@section.id}/points/0/votes.json" }
    assert_response :unprocessable_entity
  end

  # The pages send no CSRF token, so these calls have to work without one.
  def test_changes_work_with_forgery_protection_on
    ActionController::Base.allow_forgery_protection = true
    post "#{@base}/#{@section.id}/points.json", :params => { :point => { :message => "New idea" } }
    assert_response :created
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  # The old page for deleted stickies, which anyone could open, is gone.
  def test_there_is_no_admin_page
    @point.destroy
    ["show_deleted/Sprint%2012/#{retros(:one).id}/devilthegr8", "restore_deleted/#{@point.id}"].each do |page|
      assert_raises(ActionController::RoutingError) { get "/admin/#{page}" }
    end
    assert_not Point.exists?(@point.id)
  end

  private

  def merge(other, merged_message:)
    put "#{@base}/1/points/#{@point.id}", :params => { :point => {
      :message => "Both", :oldmessage => "Pairing helped", :merged_id => other.id, :merged_message => merged_message
    } }
  end
end
