omni_auth = YAML::load(File.read(Rails.root.join('config/omniauth.yml')))[Rails.env]

OmniAuth.config.full_host = omni_auth['host']

# Notes that the login began with the Login button here, which boards made as a guest depend on.
OmniAuth.config.before_request_phase { |env| GuestBoards.login_started(env) }

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :google_oauth2, omni_auth['id'], omni_auth['secret'], :scope => 'email, profile', :provider_ignores_state => true, :skip_jwt => true
end
