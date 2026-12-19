require File.dirname(__FILE__) + '/../test_helper'

class RetroTest < ActiveSupport::TestCase
  def test_name_cannot_contain_a_dot
    retro = Retro.new(:name => "v1.0", :description => "x")
    assert_not retro.valid?
    assert retro.errors[:name].any?
  end

  def test_owner_is_optional
    assert Retro.new(:name => "Board", :description => "x").valid?
  end

  def test_reaches_points_through_sections
    assert_equal 2, retros(:one).points.count
    assert_equal 0, retros(:two).points.count
  end
end
