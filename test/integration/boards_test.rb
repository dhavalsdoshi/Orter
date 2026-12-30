require File.dirname(__FILE__) + '/../test_helper'

class BoardsTest < ActionDispatch::IntegrationTest
  BOARD = { :name => "Retro & more", :description => "Our board", :numberOfSections => "2",
            :sectionname0 => "Good", :sectionname1 => "Bad" }

  def test_home_page
    get "/"
    assert_response :success
    assert_select "form input[name=name][pattern=?]", "^[^.]*$"
    assert_select "#sectionWrapper input", 10
    assert_select ".count", /2\s+Ideaz on\s+2\s+Boardz/
  end

  # The theme is kept in a cookie, and every page has the button to change it.
  def test_pages_are_light_unless_dusk_was_chosen
    ["/", "/for/Sprint%2012/#{retros(:one).id}", "/page/faq", "/terms", "/developers.html"].each do |page|
      [nil, "light", "x\"onload=1"].each do |other|
        cookies["theme"] = other
        get page
        assert_select "html[data-theme]", 0, page
        assert_select "button.themeSwitch", 1, page
      end
      cookies["theme"] = "dusk"
      get page
      assert_select "html[data-theme=dusk]", 1, page
      assert_select "meta[name=theme-color][content='#14122E']"
    end
  end

  def test_create_from_the_form
    assert_difference("Retro.count", 1) { post "/retros", :params => BOARD }
    board = Retro.order(:id).last
    assert_equal "Retro &amp; more", board.name
    assert_equal "v1", board.terms_version_accepted
    assert_equal %w(Good Bad), board.sections.order(:id).map(&:name)
    assert_response :redirect
    follow_redirect!
    assert_response :success
  end

  def test_rejected_board_shows_the_form_again
    assert_no_difference("Retro.count") { post "/retros", :params => BOARD.merge(:name => "v1.0") }
    assert_response :success
    assert_select "h4.error", /Error creating board/
  end

  def test_a_new_board_has_up_to_12_sections
    board = lambda do |count|
      BOARD.merge(:numberOfSections => count.to_s).merge((0...count).to_h { |i| [:"sectionname#{i}", "S#{i}"] })
    end
    assert_no_difference(["Retro.count", "Section.count"]) do
      post "/api/retros.json", :params => board.call(13), :as => :json
      assert_response :unprocessable_entity
      assert_equal "A board can have up to 12 sections.", response.parsed_body["error"]
      post "/retros", :params => board.call(13)
      assert_response :unprocessable_entity
      assert_select "h4.error", /up to 12 sections/
    end
    assert_difference("Section.count", 24) do
      post "/api/retros.json", :params => board.call(12), :as => :json
      post "/retros", :params => board.call(12)
    end
  end

  def test_create_through_the_json_api
    assert_difference("Retro.count", 1) { post "/api/retros.json", :params => BOARD, :as => :json }
    assert_response :success
    assert_equal %w(Good Bad), response.parsed_body["sections"].map { |s| s["name"] }
  end

  def test_json_api_accepts_a_charset
    without_recaptcha_bypass do
      assert_difference("Retro.count", 1) do
        post "/api/retros.json", :params => BOARD.to_json,
             :headers => { "CONTENT_TYPE" => "application/json; charset=utf-8" }
      end
    end
    assert_response :success
  end

  def test_show
    get "/for/Sprint%2012/#{retros(:one).id}"
    assert_response :success
    assert_select "meta[name=retroName][content=?]", "Sprint 12"
    assert_select ".section", 2
    assert_select ".sectionTitle", "Went Well"
    assert_select "textarea[data-board-id=?]", retros(:one).id.to_s
    assert_select "#search[placeholder=?]", "Start typing to filter stickies"
    assert_select "select#sortBy option", 2
  end

  # Phones get the same responsive board as everyone else.
  def test_missing_board_is_not_found
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/no-such-board/999999" }
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/wrong-name/#{retros(:one).id}" }
    assert_raises(ActiveRecord::RecordNotFound) { get "/for/no-such-board/999999.json" }
    assert_raises(ActiveRecord::RecordNotFound) { get "/retros/export/999999/no-such-board.pdf" }
    assert_raises(ActiveRecord::RecordNotFound) { get "/retros/no-such-board/999999/points.json" }
  end

  def test_unknown_page_is_not_found
    assert_raises(ActionController::RoutingError) { get "/page/no-such-page" }
  end

  def test_public_pages_have_search_and_share_tags
    get "/"
    assert_select "link[rel=canonical][href=?]", "https://ideaboardz.com/"
    assert_select "meta[name=description][content]"
    assert_select "meta[property='og:image'][content=?]", "https://ideaboardz.com/og-image.png"
    assert_select "meta[name=robots]", 0
    get "/page/androidFaq"
    assert_select "link[rel=canonical][href=?]", "https://ideaboardz.com/page/faq"
  end

  def test_boards_stay_out_of_search_results
    get "/for/Sprint%2012/#{retros(:one).id}"
    assert_select "meta[name=robots][content=?]", "noindex, nofollow"
    assert_select "link[rel=canonical]", 0
  end

  def test_show_on_a_phone
    get "/for/Sprint%2012/#{retros(:one).id}", :headers => { "User-Agent" => IPHONE }
    assert_response :success
    assert_select "meta[name=viewport]"
    assert_select ".section", 2
    assert_select "#search"
    assert_select "script[src^=?]", "/assets/board-"
  end

  def test_show_as_json
    get "/api/retros/#{retros(:one).id}/Sprint%2012.json"
    assert_response :success
    assert_equal "Sprint 12", response.parsed_body["name"]
    assert_equal 2, response.parsed_body["sections"].size
    assert_not response.parsed_body.key?("created_at")
  end

  def test_export_to_pdf
    get "/retros/export/#{retros(:one).id}/Sprint%2012.pdf"
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_match(/attachment; filename="Sprint 12.pdf"/, response.headers["Content-Disposition"])
    assert response.body.start_with?("%PDF-")
  end

  def test_export_to_excel
    get "/retros/export/#{retros(:one).id}/Sprint%2012.xlsx"
    assert_response :success
    assert_equal "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", response.media_type
    assert_match(/attachment; filename="Sprint 12.xlsx"/, response.headers["Content-Disposition"])
    assert response.body.start_with?("PK"), "an .xlsx file is a zip archive"
  end

  def test_old_excel_address_leads_to_the_new_file
    get "/retros/export/#{retros(:one).id}/Sprint%2012.xls"
    assert_redirected_to "/retros/export/#{retros(:one).id}/Sprint%2012.xlsx"
  end

  def test_static_pages
    ["/page/faq", "/page/androidFaq", "/terms"].each do |path|
      get path
      assert_response :success, path
    end
  end

  private

  # Recaptcha skips verification in the test environment. Turn it back on, with no
  # token in the request, so only the JSON branch of the action can save the board.
  def without_recaptcha_bypass
    original = Recaptcha.configuration.skip_verify_env
    Recaptcha.configuration.skip_verify_env = []
    yield
  ensure
    Recaptcha.configuration.skip_verify_env = original
  end
end
