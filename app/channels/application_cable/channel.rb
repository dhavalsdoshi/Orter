module ApplicationCable
  # What the channels about a board share. Anything a browser sends here can be made up, so it is all checked.
  class Channel < ActionCable::Channel::Base
    MOST_CHANNELS = 2 # a page follows each of ours once

    private

    # The board that a browser asks to follow. Like the page itself, this needs its name as well as its id.
    # Both are taken as single values: a list of guesses must not be looked up in one go.
    def requested_board
      return if connection.subscriptions.identifiers.size > MOST_CHANNELS

      id, name = params.values_at(:id, :name)
      Retro.at(id, name) if id.to_s.match?(/\A\d{1,18}\z/) && name.is_a?(String)
    end

    # A page asks when its connection starts. One that asks again and again gets no answer.
    def asked_too_soon?
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      return true if @asked_at && now - @asked_at < 1

      @asked_at = now
      false
    end

    def log_redis_error(error)
      Rails.logger.error "#{self.class}: #{error.class} #{error.message}"
    end
  end
end
