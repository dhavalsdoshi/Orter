require File.dirname(__FILE__) + '/../test_helper'

class ChecklistsTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  setup do
    Rails.cache.clear
    @board = retros(:one)
    @section = @board.sections.create!(:name => "Action Items") # the last section
    sections(:went_well).points.update_all(:section_id => @section.id)
    @point = points(:pairing)
  end

  def address(board: @board.id, name: "Sprint%2012", section: @section.id)
    "/api/retros/#{board}/#{name}/sections/#{section}"
  end

  def make_checklist(on = true, **at)
    put "#{address(**at)}/checklist", :params => { :on => on }
  end

  def tick(done = true, point: @point, **at)
    put "#{address(**at)}/points/#{point.id}/done", :params => { :done => done }
  end

  def polled
    get "/retros/Sprint%2012/#{@board.id}/points.json"
    response.parsed_body.to_h { |point| [point["message"], point["done"]] }
  end

  def checklists
    polled
    response.headers["X-Checklists"]
  end

  def test_sections_are_stickies_until_someone_changes_them
    get "/for/Sprint%2012/#{@board.id}"
    assert_select ".section", 3
    assert_select ".section.isChecklist", 0
    assert_select ".section:last-child h2", "Action Items"
    assert_equal "", checklists
    assert_equal [false, false], polled.values
  end

  def test_the_last_section_becomes_a_checklist_without_logging_in
    @section.update!(:name => "कार्य सूची")
    make_checklist
    assert_response :success
    assert_equal true, response.parsed_body["checklist"]
    get "/for/Sprint%2012/#{@board.id}"
    assert_select ".section.isChecklist", 1
    assert_select "#section#{@section.id}.isChecklist h2", "कार्य सूची"
    assert_equal @section.id.to_s, checklists
  end

  def test_the_stickies_already_there_become_open_items_and_can_be_ticked
    make_checklist
    assert_equal({ "Pairing helped" => false, "Deploys & rollbacks" => false }, polled)
    tick
    assert_response :success
    assert_equal({ "Pairing helped" => true, "Deploys & rollbacks" => false }, polled)
    tick false
    assert_equal [false, false], polled.values
  end

  def test_only_the_last_section_can_become_one
    make_checklist :section => sections(:went_well).id
    assert_response :unprocessable_entity
    assert_equal 0, Checklist.count
  end

  def test_a_checklist_that_is_no_longer_last_still_works_and_can_be_turned_back
    make_checklist
    @board.sections.create!(:name => "Added later")
    make_checklist
    tick
    assert_response :success
    make_checklist false
    assert_response :success
    make_checklist
    assert_response :unprocessable_entity
    assert_equal "", checklists
  end

  def test_doing_it_twice_is_the_same_as_once
    2.times { make_checklist }
    assert_response :success
    2.times { tick }
    assert_response :success
    assert_equal [1, 1], [Checklist.count, Completion.count]
  end

  def test_ticks_come_back_after_a_spell_as_stickies
    make_checklist
    tick
    make_checklist false
    assert_equal "", checklists
    make_checklist
    assert polled["Pairing helped"]
  end

  def test_everyone_polling_sees_a_change_at_once
    store, Rails.cache = Rails.cache, ActiveSupport::Cache::MemoryStore.new
    assert_equal "", checklists
    make_checklist
    assert_equal @section.id.to_s, checklists
    tick
    assert polled["Pairing helped"]
  ensure
    Rails.cache = store
  end

  def test_it_needs_the_boards_name_and_its_own_section
    assert_no_difference(["Checklist.count", "Completion.count"]) do
      [{ :name => "Guess" }, { :board => 0 }, { :section => sections(:elsewhere).id }, { :section => 0 }].each do |wrong|
        make_checklist(**wrong)
        assert_response :unprocessable_entity
        tick(**wrong)
        assert_response :unprocessable_entity
      end
      put "#{address}/checklist"
      assert_response :unprocessable_entity
      put "#{address}/checklist", :params => { :on => { :a => 1 } }
      assert_response :unprocessable_entity
    end
  end

  def test_only_an_item_of_the_checklist_can_be_ticked
    tick
    assert_response :unprocessable_entity
    make_checklist
    tick :point => Point.create!(:section => sections(:elsewhere), :message => "x")
    assert_response :unprocessable_entity
    tick "maybe"
    assert_response :unprocessable_entity
    assert_equal 0, Completion.count
  end

  def test_an_item_stays_done_when_edited_moved_or_restored
    make_checklist
    tick
    put "#{address}/points/#{@point.id}", :params => { :point => { :message => "New", :oldmessage => "Pairing helped" } }
    put "#{address}/points/#{@point.id}", :params => { :point => { :section_id => sections(:to_improve).id, :oldmessage => "New" } }
    assert polled["New"]
    @point.reload.destroy
    Point::Deleted.find(@point.id).undestroy!
    assert Point.find(@point.id).done
  end

  def test_merged_items_are_done_only_if_both_were
    other = points(:deploys)
    @point.complete(true)
    @point.merge!(other, "Both")
    assert_not @point.reload.done

    third = Point.create!(:section => @section, :message => "Third")
    [@point, third].each { |point| point.complete(true) }
    @point.merge!(third, "All")
    assert @point.reload.done
  end

  def test_live_boards_are_told
    Rails.configuration.x.live_updates = true
    make_checklist
    tick
    sent = broadcasts("board_#{@board.id}").map { |message| JSON.parse(message) }
    assert_equal({ "id" => @section.id, "checklist" => true }, sent[0]["section"])
    assert_equal [@point.id, true], sent[1]["saved"].values_at("id", "done")
    make_checklist false
    assert_equal false, JSON.parse(broadcasts("board_#{@board.id}").last)["section"]["checklist"]
  ensure
    Rails.configuration.x.live_updates = false
  end

  def test_exports_say_what_is_done
    make_checklist
    tick
    get "/retros/export/#{@board.id}/Sprint%2012.pdf"
    assert_response :success
    get "/retros/export/#{@board.id}/Sprint%2012.xlsx"
    sheets = {}
    Zip::InputStream.open(StringIO.new(response.body)) { |zip| while (entry = zip.get_next_entry) do sheets[entry.name] = zip.read end }
    texts = Nokogiri::XML(sheets["xl/sharedStrings.xml"]).remove_namespaces!.xpath("//t").map(&:text)
    assert_equal [1, 1], [texts.count("Done"), texts.count("Yes")]
  end
end
