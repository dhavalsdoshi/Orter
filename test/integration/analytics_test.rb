require File.dirname(__FILE__) + '/../test_helper'

class AnalyticsTest < ActionDispatch::IntegrationTest
  def test_analytics_loads_only_on_the_live_site
    get "/"
    assert_no_match(/googletagmanager/, response.body)
  end

  def test_advertising_features_are_off_before_analytics_starts
    script = analytics_on_the_live_site
    start = script.index("gtag('config', 'G-JCCCCLW69W'")
    assert start
    %w[allow_google_signals allow_ad_personalization_signals].each do |setting|
      off = script.index("gtag('set', '#{setting}', false)")
      assert off && off < start, setting
    end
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
