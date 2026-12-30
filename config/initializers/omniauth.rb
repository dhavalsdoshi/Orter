omni_auth = YAML.load_file(Rails.root.join('config/omniauth.yml'))[Rails.env]

# Where Google sends people back to after they log in.
OmniAuth.config.full_host = omni_auth['host']

# From the environment or config/application.yml on the live site, and from omniauth.yml everywhere else.
google_id = ENV['GOOGLE_CLIENT_ID'].presence || omni_auth['id']
google_secret = ENV['GOOGLE_CLIENT_SECRET'].presence || omni_auth['secret']
if google_id.blank? || google_secret.blank?
  Rails.logger.error 'Google login will not work: set GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET'
end

# Notes that the login began with the Login button here, which boards made as a guest depend on.
OmniAuth.config.before_request_phase { |env| GuestBoards.login_started(env) }

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, google_id, google_secret, :scope => 'email, profile', :skip_jwt => true
end
