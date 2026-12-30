require File.dirname(__FILE__) + '/../test_helper'

class ThemesTest < ActionDispatch::IntegrationTest
  PAGES = ["/", "/page/faq", "/terms", "/privacy", "/developers.html"]

  def pages
    PAGES + ["/for/Sprint%2012/#{retros(:one).id}"]
  end

  def test_every_page_is_light_until_another_theme_is_chosen
    pages.each do |page|
      [nil, "light", "unknown", "x\"onload=1"].each do |cookie|
        cookies["theme"] = cookie
        get page
        assert_select "html[data-theme]", 0, page
        assert_select "meta[name=theme-color][content='#FFFFFF']"
      end
    end
  end

  def test_every_page_comes_in_the_chosen_theme_and_offers_the_next_one
    Theme::ALL.each do |theme|
      cookies["theme"] = theme.id
      pages.each do |page|
        get page
        assert_select "html[data-theme=#{theme.id}]", theme.default? ? 0 : 1, page
        assert_select "meta[name=theme-color][content='#{theme.bar_colour}']"
        assert_select ".themeOption", Theme::ALL.size
        assert_select ".themeOption:not([hidden])", :count => 1, :text => /Switch to\s*#{theme.next.name}/
      end
      get "/"
      assert_select ".lookShot:not([hidden])[data-theme-id=#{theme.id}]", 1
    end
  end

  # README, "Themes", lists these parts.
  def test_every_theme_is_complete
    settings = lambda { |css, id| css[/\[data-theme=#{id}\]\s*\{(.*?)\}/m, 1].to_s.scan(/--[a-z-]+(?=:)/).uniq.sort }
    site = lambda { |id| settings.call(Rails.root.join("app/assets/stylesheets/themes/#{id}.css").read, id) }
    error_pages = Rails.root.join("public/error-themes.css").read

    Theme::ALL.reject(&:default?).each do |theme|
      assert_equal site.call("dusk"), site.call(theme.id), "#{theme.id}.css has the same settings as dusk.css"
      assert_not_empty settings.call(error_pages, theme.id), "public/error-themes.css has #{theme.id}"
      assert_equal settings.call(error_pages, "dusk"), settings.call(error_pages, theme.id)
    end
    Theme::ALL.each do |theme|
      assert Rails.root.join("app/views/shared/theme_icons/_#{theme.id}.html.erb").exist?, "#{theme.id} has an icon"
      assert Rails.root.join("app/assets/images", theme.sample_board).exist?, "#{theme.id} has a sample board"
    end
  end
end
