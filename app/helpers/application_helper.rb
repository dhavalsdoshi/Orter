module ApplicationHelper
  # The public address used in canonical links and share tags, so they point at
  # the live site whichever host name the request came in on.
  SITE_URL = ENV.fetch("SITE_URL", "https://ideaboardz.com").chomp("/")

  DEFAULT_TITLE = "IdeaBoardz - Brainstorm, Retrospect, Collaborate".freeze
  DEFAULT_DESCRIPTION = "Free online sticky-note boards for retrospectives and brainstorming. " \
                        "Create a board, share the link, and your whole team adds ideas from anywhere.".freeze

  # Sent with the page, so a page never flashes in another theme first.
  def theme
    @theme ||= Theme.find(cookies[:theme])
  end

  def page_title
    content_for?(:title) ? content_for(:title) : DEFAULT_TITLE
  end

  def page_description
    content_for?(:description) ? content_for(:description) : DEFAULT_DESCRIPTION
  end

  # Pages that set :robots (boards, My Boardz) stay out of search results
  # and get no canonical link.
  def indexable_page?
    !content_for?(:robots)
  end

  def canonical_url
    path = content_for?(:canonical_path) ? content_for(:canonical_path) : request.path
    SITE_URL + path
  end

  def restore_stickies?
    Rails.configuration.x.restore_stickies
  end

  def show_collaborators?
    Rails.configuration.x.show_collaborators
  end

  def live_updates?
    BoardChanges.on?
  end

  # What owning a board lets someone do, for the prompts to log in.
  def owner_can(board)
    restore_stickies? ? "rename #{board}, add sections and restore deleted stickies" : "rename #{board} and add sections"
  end

  def share_image_url
    "#{SITE_URL}/og-image.png"
  end
end
