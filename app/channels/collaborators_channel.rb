# Tells everyone with a board open how many people are there. Only people who are logged in are also told
# the names of the others who are: guests listen to a stream that never carries a name.
class CollaboratorsChannel < ActionCable::Channel::Base
  # More often than Collaborators::KEPT_FOR, so that only connections that have gone are forgotten.
  periodically :still_here, every: 30.seconds

  # Like the board itself, this needs the board's name as well as its id.
  def subscribed
    board = Retro.at(params[:id], params[:name])
    return reject unless board

    @collaborators = Collaborators.new(board.id)
    @tab = "#{connection.person}:#{SecureRandom.hex(8)}"
    tell_everyone_if_changed { @collaborators.join(@tab) }
    stream_from connection.user ? stream_with_names : stream
    transmit connection.user ? with_names(@collaborators.people).merge(you: connection.user.name) : count(@collaborators.people)
  rescue Redis::BaseError => error
    logger.error "Collaborators: #{error.class} #{error.message}"
    @collaborators = nil
    reject
  end

  def unsubscribed
    tell_everyone_if_changed { @collaborators.leave(@tab) } if @collaborators
  rescue Redis::BaseError => error
    logger.error "Collaborators: #{error.class} #{error.message}"
  end

  private

  def still_here
    tell_everyone_if_changed { @collaborators.join(@tab) } if @collaborators
  rescue Redis::BaseError => error
    logger.error "Collaborators: #{error.class} #{error.message}"
  end

  def tell_everyone_if_changed
    yield
    people = @collaborators.people
    return unless @collaborators.news?(people)

    ActionCable.server.broadcast(stream, count(people))
    ActionCable.server.broadcast(stream_with_names, with_names(people)) if Collaborators.anyone_signed_in?(people)
  end

  def count(people)
    { count: people.size }
  end

  def with_names(people)
    count(people).merge(names: Collaborators.names(people))
  end

  def stream
    "collaborators_#{@collaborators.board_id}"
  end

  def stream_with_names
    "#{stream}_with_names"
  end
end
