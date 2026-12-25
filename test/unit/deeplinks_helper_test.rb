require File.dirname(__FILE__) + '/../test_helper'

class DeeplinksHelperTest < ActiveSupport::TestCase
  include DeeplinksHelper

  def test_one_section_takes_the_full_width
    assert_equal "cols-1", section_columns_class(1)
  end

  def test_two_or_four_sections_sit_in_pairs
    assert_equal "cols-2", section_columns_class(2)
    assert_equal "cols-2", section_columns_class(4)
  end

  def test_other_counts_sit_in_rows_of_three
    assert_equal "cols-3", section_columns_class(3)
    assert_equal "cols-3", section_columns_class(6)
    assert_equal "cols-3", section_columns_class(9)
  end

  def test_a_lone_last_section_is_avoided
    assert_equal "cols-3 tail-pairs", section_columns_class(7)
    assert_equal "cols-3 tail-pairs", section_columns_class(10)
  end

  def test_sticky_colours_repeat_every_six_sections
    assert_equal "yellow", get_sticky_color(0)
    assert_equal "blue", get_sticky_color(5)
    assert_equal "yellow", get_sticky_color(6)
  end
end
