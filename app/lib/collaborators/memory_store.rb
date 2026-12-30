class Collaborators
  # For one process only: development and tests.
  class MemoryStore
    include MonitorMixin

    attr_reader :peaks

    def initialize
      super
      @lists = Hash.new { |lists, name| lists[name] = {} }
      @told = {}
      @peaks = {}
    end

    def add(list, tab)
      synchronize { @lists[list][tab] = Time.now }
    end

    def remove(list, tab)
      synchronize { @lists[list].delete(tab) }
    end

    def entries(list)
      synchronize do
        @lists[list].delete_if { |_, heard_at| heard_at < KEPT_FOR.seconds.ago }
        @lists[list].keys
      end
    end

    def last_told(list)
      synchronize { @told[list] }
    end

    def told(list, summary)
      synchronize { @told[list] = summary }
    end

    def record_peak(day, size)
      synchronize { @peaks[day] = [size, @peaks[day].to_i].max }
    end
  end
end
