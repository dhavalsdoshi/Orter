# The board's owner can look through its deleted stickies and put them back.
class DeletedPointsController < ApplicationController
  PER_PAGE = 50

  before_action :require_feature, :find_own_board
  around_action :only => :restore do |_, change|
    while_unlocked(@retrospective, &change)
  end

  # A page of the list, newest first. shown is how many the window already has.
  def index
    shown = [params[:shown].to_i, 0].max
    page = deleted_points.order(:deleted_at => :desc, :id => :desc).offset(shown).limit(PER_PAGE + 1).to_a
    @more = page.size > PER_PAGE
    @points = page.first(PER_PAGE)
    @votes = Vote.where(:point_id => @points.map(&:id)).group(:point_id).count
    @sections = @retrospective.sections.each_with_index.to_h { |section, index| [section.id, [section, index]] }
    render :layout => false
  end

  def restore
    deleted = deleted_points.find(params[:point_id])
    deleted.undestroy!
    stickies_changed(@retrospective, deleted.id)
    render :json => Point.find(deleted.id).to_json(:methods => Point::SHOWN)
  end

  private

  # While the feature is off, its addresses do not exist for anyone.
  def require_feature
    raise ActionController::RoutingError, "Not Found" unless helpers.restore_stickies?
  end

  def find_own_board
    @retrospective = Retro.at!(params[:id], params[:name])
    head :forbidden unless @retrospective.editable_by?(current_user)
  end

  def deleted_points
    Point::Deleted.where(:section_id => @retrospective.section_ids)
  end
end
