require File.dirname(__FILE__) + '/../test_helper'

class PointTest < ActiveSupport::TestCase
  def test_votes_count
    assert_equal 1, points(:pairing).votes_count
    assert_equal 0, points(:deploys).votes_count
  end

  def test_destroy_archives_the_point
    point = points(:deploys)
    point.destroy

    assert_not Point.exists?(point.id)
    archived = Point::Deleted.find(point.id)
    assert_equal point.message, archived.message
    assert_equal point.section_id, archived.section_id
    assert_not_nil archived.deleted_at
  end

  def test_undestroy_restores_the_point
    point = points(:deploys)
    point.destroy
    Point::Deleted.find(point.id).undestroy!

    assert_equal point.message, Point.find(point.id).message
    assert_not Point::Deleted.exists?(point.id)
  end
end
