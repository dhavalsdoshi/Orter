require File.dirname(__FILE__) + '/../test_helper'

class AnalyticsTest < ActionDispatch::IntegrationTest
  def test_analytics_loads_only_on_the_live_site
    get "/"
    assert_no_match(/googletagmanager/, response.body)
  end

  def test_advertising_features_are_off_before_analytics_starts
    script = analytics_on_the_live_site
    start = script.index("gtag('config', id")
    assert start
    assert_includes script, "var id = 'G-JCCCCLW69W'"
    %w[allow_google_signals allow_ad_personalization_signals].each do |setting|
      off = script.index("gtag('set', '#{setting}', false)")
      assert off && off < start, setting
    end
  end

  # Google Analytics may only be asked for by start(), which cookie_choice.js calls after "Accept".
  def test_analytics_waits_for_permission
    script = analytics_on_the_live_site
    assert_no_match(/<script[^>]*src=/, script)
    assert_no_match(/siteAnalytics\.start\(\)/, script)
    starts = Dir[Rails.root.join("app/assets/javascripts/*.js")].flat_map { |file| File.read(file).lines.grep(/siteAnalytics\.start\(\)/) }
    assert_equal 1, starts.size
    assert_match(/if \(choice\(\) === 'yes'\)/, starts.first)
  end

  def test_every_page_asks_with_two_equal_buttons
    ["/", "/page/faq", "/terms", "/privacy", "/developers.html", "/for/Sprint%2012/#{retros(:one).id}"].each do |page|
      get page
      assert_select ".cookieBanner[hidden]", 1, page
      assert_select ".cookieActions button[class=button]", 2
      assert_select ".cookieBanner a[href='/privacy']"
    end
  end

  def test_the_answer_can_be_changed_later
    get "/"
    assert_select ".siteFooter button.cookieSettings", 1
    get "/privacy"
    assert_select "main button.cookieSettings", 1
  end

  # Only the site's own options may be sent. Names, stickies and searches are what people typed.
  def test_clicks_send_nothing_that_people_typed
    allowed = ["$('#sortBy').val()", "$('#NumberOfSections option:selected').text().trim()", "id"]
    calls = Dir[Rails.root.join("app/assets/javascripts/*.js")].flat_map { |file| File.read(file).scan(/\$a\.trackEvent\((.*)\);/).flatten }
    assert_operator calls.size, :>, 10
    calls.each do |arguments|
      choice = arguments[/\A'\w+', '\w+'(?:, (.*))?\z/, 1]
      assert_match(/\A'\w+', '\w+'/, arguments)
      assert_includes allowed + [nil], choice, arguments
    end
  end

  private

  def analytics_on_the_live_site
    env = Rails.env
    Rails.env = "production"
    ApplicationController.render(partial: "shared/analytics")
  ensure
    Rails.env = env
  end
end
