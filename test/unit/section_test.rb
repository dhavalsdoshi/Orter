require File.dirname(__FILE__) + '/../test_helper'

class SectionTest < ActiveSupport::TestCase
  def test_needs_a_board
    assert_not Section.new(:name => "Orphan").valid?
  end
end
