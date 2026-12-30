ENV["RAILS_ENV"] = "test"
ENV["RECAPTCHA_PUBLIC_KEY"] ||= "test-site-key"
ENV["RECAPTCHA_PRIVATE_KEY"] ||= "test-secret-key"
# Stand-ins: tests never reach Google.
ENV['GOOGLE_CLIENT_ID'] ||= 'test-id'
ENV['GOOGLE_CLIENT_SECRET'] ||= 'test-secret'
require File.expand_path('../../config/environment', __FILE__)
require 'rails/test_help'

OmniAuth.config.test_mode = true
OmniAuth.config.logger = Logger.new(File::NULL)

class ActiveSupport::TestCase
  # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
  fixtures :all
end

class ActionDispatch::IntegrationTest
  IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) Mobile/15E148"

  def sign_in_as(user)
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: "1234", info: { email: user.uid, name: user.name }
    )
    get "/auth/google_oauth2/callback"
  end
end
