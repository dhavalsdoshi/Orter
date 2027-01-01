require File.dirname(__FILE__) + '/../test_helper'

class OutsideServicesTest < ActionDispatch::IntegrationTest
  # captcha.js adds the script when someone starts on the create form.
  def test_the_home_page_does_not_load_recaptcha_by_itself
    get "/"
    assert_select "script[src*=recaptcha]", 0
    assert_select ".captcha[data-src*='recaptcha/api.js']", 1
  end
end
