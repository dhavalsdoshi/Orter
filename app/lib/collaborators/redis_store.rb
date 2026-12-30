class Collaborators
  class RedisStore
    PREFIX = "orter:collaborators:"
    TURNS_KEPT_FOR = 24 * 60 * 60
    PEAKS_KEPT_FOR = 180 * 24 * 60 * 60

    def initialize(url)
      @redis = Redis.new(url: url, timeout: 1)
    end

    def add(list, tab)
      @redis.pipelined do |redis|
        redis.zadd(PREFIX + list, now, tab)
        redis.expire(PREFIX + list, KEPT_FOR)
      end
    end

    def remove(list, tab)
      @redis.zrem(PREFIX + list, tab)
    end

    def entries(list)
      @redis.zremrangebyscore(PREFIX + list, "-inf", now - KEPT_FOR)
      @redis.zrange(PREFIX + list, 0, -1)
    end

    def size(list)
      @redis.zremrangebyscore(PREFIX + list, "-inf", now - KEPT_FOR)
      @redis.zcard(PREFIX + list)
    end

    def next_turn(list)
      @redis.pipelined do |redis|
        redis.incr("#{PREFIX}#{list}:turn")
        redis.expire("#{PREFIX}#{list}:turn", TURNS_KEPT_FOR)
      end.first
    end

    def latest_turn(list)
      @redis.get("#{PREFIX}#{list}:turn").to_i
    end

    def last_told(list)
      @redis.get("#{PREFIX}#{list}:told")
    end

    def told(list, summary)
      @redis.set("#{PREFIX}#{list}:told", summary, ex: KEPT_FOR)
    end

    def record_peak(day, size)
      return unless size > @redis.hget("#{PREFIX}peaks", day).to_i

      @redis.hset("#{PREFIX}peaks", day, size)
      @redis.expire("#{PREFIX}peaks", PEAKS_KEPT_FOR)
    end

    def peaks
      @redis.hgetall("#{PREFIX}peaks").transform_values(&:to_i)
    end

    private

    def now
      Time.now.to_f
    end
  end
end
