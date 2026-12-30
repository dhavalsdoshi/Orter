# Where Google sends people back to after they log in.
OmniAuth.config.full_host = Rails.env.production? ? 'https://ideaboardz.com' : 'http://localhost:3000'

# The Google login's id and secret come from the environment or config/application.yml. Never commit them.
if Rails.env.production? && (ENV['GOOGLE_CLIENT_ID'].blank? || ENV['GOOGLE_CLIENT_SECRET'].blank?)
  Rails.logger.error 'Google login will not work: set GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET'
end

# Notes that the login began with the Login button here, which boards made as a guest depend on.
OmniAuth.config.before_request_phase { |env| GuestBoards.login_started(env) }

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, ENV['GOOGLE_CLIENT_ID'], ENV['GOOGLE_CLIENT_SECRET'], :scope => 'email, profile', :skip_jwt => true
end
