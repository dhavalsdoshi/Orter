class ApplicationController < ActionController::Base
  include GuestBoards

  helper :all # include all helpers, all the time

  # The board pages and the JSON API send no CSRF token, so a request without one
  # runs with an empty session instead of being rejected.
  protect_from_forgery with: :null_session

  def current_user
    @user ||= User.find session[:user_id] if session[:user_id]
  end

  private

  # For the actions that change a board's stickies. The whole action runs while the board can't be locked or deleted.
  def while_unlocked(board, &change)
    board.while_unlocked(&change)
  rescue Retro::Locked
    render :json => { :error => Retro::LOCKED }, :status => :locked
  end

  # After a change to a board's stickies: the next browser to ask gets the new list, and those with a live
  # connection are told. Both wait until the change is really saved, or they would pass on the board as it was.
  def stickies_changed(board, *point_ids)
    once_saved do
      board.clear_points_cache
      board_changes_by_this_request(board).tell(*point_ids)
    end
  end

  # The same, after a section becomes a checklist or goes back to stickies.
  def checklist_changed(board, section)
    once_saved do
      board.clear_points_cache
      board_changes_by_this_request(board).tell_checklist(section.id)
    end
  end

  def once_saved(&block)
    ActiveRecord.after_all_transactions_commit(&block)
  end

  def board_changes_by_this_request(board)
    BoardChanges.new(board.id, request_id: request.headers["X-Change-Request"])
  end
end
