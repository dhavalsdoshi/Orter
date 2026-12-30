require_relative 'boot'

require 'rails'
# Only the frameworks the app uses. Loading Active Storage as well would stop
# production from booting, because there is no config/storage.yml.
require 'active_model/railtie'
require 'active_job/railtie'
require 'active_record/railtie'
require 'action_controller/railtie'
require 'action_mailer/railtie'
require 'action_view/railtie'
require 'action_cable/engine'
require 'rails/test_unit/railtie'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Gorter
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Docker points this at config/database.docker.yml, so a local database.yml is left alone.
    config.paths["config/database"] = ENV["DATABASE_CONFIG"] if ENV["DATABASE_CONFIG"]

    # Features that are off until switched on in the server's environment.
    # RESTORE_STICKIES=true lets a board's owner see and restore its deleted stickies.
    config.x.restore_stickies = ENV["RESTORE_STICKIES"] == "true"
    # SHOW_COLLABORATORS=true shows who has a board open, over a WebSocket at /cable.
    config.x.show_collaborators = ENV["SHOW_COLLABORATORS"] == "true"
    config.x.live_connections_per_worker = ENV.fetch("LIVE_CONNECTIONS_PER_WORKER", 125).to_i
    # LIVE_UPDATES=true sends changes to stickies over the same connection, instead of browsers asking for them.
    config.x.live_updates = ENV["LIVE_UPDATES"] == "true"
    config.action_cable.mount_path = nil unless config.x.show_collaborators || config.x.live_updates

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.
  end
end
