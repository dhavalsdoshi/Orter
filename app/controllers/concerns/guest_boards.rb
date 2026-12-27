# Boards made without logging in. The browser that made them keeps a signed list of their ids, and the
# person who next logs in from that browser becomes their owner. The signature stops anyone from
# editing the list to claim somebody else's board.
module GuestBoards
  LIST = :guest_boards
  LOGIN_STARTED = :login_started
  MAX_BOARDS = 100
  KEPT_FOR = 1.year

  # Logging in finishes on ideaboardz.com even when it starts on www.ideaboardz.com, so both share these cookies.
  SHARED = { :domain => :all, :httponly => true, :same_site => :lax }.freeze

  # Called as a login starts, which only a form on this site can do (see config/initializers/omniauth.rb).
  def self.login_started(env)
    request = ActionDispatch::Request.new(env)
    request.cookie_jar.signed[LOGIN_STARTED] = SHARED.merge(:value => true, :expires => 15.minutes, :secure => request.ssl?)
  end

  private

  def remember_guest_board(retro)
    ids = (guest_board_ids - [retro.id]).push(retro.id).last(MAX_BOARDS)
    cookies.signed[LIST] = SHARED.merge(:value => ids, :expires => KEPT_FOR, :secure => request.ssl?)
  end

  def guest_board_ids
    Array(cookies.signed[LIST]).grep(Integer)
  end

  # The boards on this browser's list that still have no owner.
  def guest_boards
    ids = guest_board_ids
    ids.empty? ? Retro.none : Retro.where(:id => ids, :user_id => nil)
  end

  # Makes the person the owner of this browser's guest boards, and returns how many there were.
  # A login that did not start on this site gets nothing: a link from elsewhere could log
  # someone in to another person's account, which would then receive their boards.
  def claim_guest_boards(user)
    started_here = cookies.signed[LOGIN_STARTED]
    cookies.delete(LOGIN_STARTED, :domain => :all)
    return 0 unless started_here

    claimed = guest_boards.to_a.select do |board|
      # Checked again in the update, in case two logins race for the same board.
      Retro.where(:id => board.id, :user_id => nil).update_all(:user_id => user.id) == 1
    end
    user.retros << (claimed - user.retros.where(:id => claimed.map(&:id)))
    cookies.delete(LIST, :domain => :all)
    claimed.size
  end
end
