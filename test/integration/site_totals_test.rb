require File.dirname(__FILE__) + '/../test_helper'

class SiteTotalsTest < ActionDispatch::IntegrationTest
  setup { Rails.cache.clear }

  def counts_asked_for
    asked = 0
    counter = ->(*, payload) { asked += 1 if payload[:sql].match?(/SELECT COUNT\(\*\) FROM `(points|retros)`\z/) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/" }
    asked
  end

  def test_the_home_page_counts_once_and_then_remembers
    assert_equal 2, counts_asked_for
    assert_equal 0, counts_asked_for
    assert_select ".count", /#{Point.count} Ideaz on #{Retro.count} Boardz/
  end

  def test_it_counts_again_later
    counts_asked_for
    travel SiteTotals::KEPT_FOR + 2.minutes
    assert_equal 2, counts_asked_for
  end

  def test_a_persons_boards_are_found_by_index
    columns = ActiveRecord::Base.connection.indexes(:retros_users).map(&:columns)
    assert_includes columns, ["user_id"]
    assert_includes columns, ["retro_id"]
  end
end
