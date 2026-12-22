require File.dirname(__FILE__) + '/../test_helper'

class ContributorsPageTest < ActionDispatch::IntegrationTest
  test "the contributors page links its stylesheet and pictures by their fingerprinted names" do
    get '/developers.html'

    assert_response :success
    assert_select 'link[rel=stylesheet][href^="/assets/contributors-"][href$=".css"]'
    assert_select 'img[src^="/assets/contributors/images/anay-"]'
    assert_select 'img[src^="/assets/ideaboardz-"]'
  end
end
