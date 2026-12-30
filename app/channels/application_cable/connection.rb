module ApplicationCable
  # An open board's live connection. Nobody needs to log in to have one.
  class Connection < ActionCable::Connection::Base
    # Past the limit a browser is told not to try again. Its board works as usual, without showing who is here.
    def connect
      reject_unauthorized_connection if ActionCable.server.connections.size >= Rails.configuration.x.live_connections_per_worker
    end

    def user
      @user ||= User.find_by(id: session["user_id"]) if session["user_id"]
    end

    # Someone logged in is one person wherever they are, and a guest is one person in every tab of their browser.
    def person
      @person ||= user ? "#{Collaborators::SIGNED_IN}#{user.id}" : Digest::SHA256.hexdigest(session["session_id"] || SecureRandom.uuid)
    end

    private

    def session
      @session ||= cookies.encrypted[Rails.application.config.session_options[:key]].then { |kept| kept.is_a?(Hash) ? kept : {} }
    end
  end
end
