# Each Puma worker keeps listening to Redis. If Redis restarts, Action Cable tries again as often as
# reconnect_attempts in config/cable.yml says, and then never again. So that says to keep trying for a long
# time, but only for listening: sending a change must fail at once, as someone is waiting for their sticky.
require "action_cable/subscription_adapter/redis"

ActionCable::SubscriptionAdapter::Redis.redis_connector = ->(config) do
  Redis.new(config.except(:adapter, :channel_prefix, :reconnect_attempts).merge(timeout: 1))
end
