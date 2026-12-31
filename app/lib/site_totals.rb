# How many stickies and boards there are, for the home page. Counting tens of millions of rows takes seconds, so
# the numbers are kept for a while. When they run out, one visitor waits for the new count and others see the old one.
class SiteTotals
  KEPT_FOR = 6.hours

  def self.stickies
    total(Point)
  end

  def self.boards
    total(Retro)
  end

  def self.total(model)
    Rails.cache.fetch("site_totals/#{model.table_name}", expires_in: KEPT_FOR, race_condition_ttl: 1.minute) { model.count }
  end
  private_class_method :total
end
