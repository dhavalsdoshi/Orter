# The changes to a board's stickies, as they happen (see BoardChanges).
class BoardChannel < ApplicationCable::Channel
  # Every so often each browser hears the number of the latest change, and can tell if it missed one.
  periodically :tell_latest, every: 30.seconds

  def subscribed
    @board = requested_board if BoardChanges.on?
    return reject unless @board

    BoardChanges.new(@board.id).latest_turn # raises unless Redis is there to pass changes on
    stream_from BoardChanges.stream(@board.id)
  rescue Redis::BaseError => error
    log_redis_error(error)
    reject
  end

  # The browser asks this once it is listening.
  def latest
    tell_latest unless asked_too_soon?
  end

  private

  # Without Redis no changes would come, so the browser is let go, and asks for them itself.
  def tell_latest
    transmit({ latest: BoardChanges.new(@board.id).latest_turn }) if @board
  rescue Redis::BaseError => error
    log_redis_error(error)
    connection.close(reason: ActionCable::INTERNAL[:disconnect_reasons][:server_restart])
  end
end
