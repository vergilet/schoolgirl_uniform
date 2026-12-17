# frozen_string_literal: true

module SchoolgirlUniform
  module Storage
    # Keeps answers in Redis. Takes a redis-rb client or a
    # ConnectionPool of them; the redis gem is not a dependency of this gem.
    #
    #   wizard_storage :redis, redis: Redis.new(url: ENV["REDIS_URL"]), expires_in: 2.hours
    class Redis
      def initialize(redis:, expires_in: 1.day, namespace: "schoolgirl_uniform")
        @redis = redis
        @expires_in = expires_in
        @namespace = namespace
      end

      def read(key)
        with_redis { |redis| redis.get(redis_key(key)) }
      end

      # expires_in: nil keeps answers until the wizard is finished.
      def write(key, value)
        expiry = @expires_in ? { ex: @expires_in.to_i } : {}
        with_redis { |redis| redis.set(redis_key(key), value, **expiry) }
      end

      def delete(key)
        with_redis { |redis| redis.del(redis_key(key)) }
      end

      private

      # A client answers `get` itself; a ConnectionPool hands one out with `with`.
      # (respond_to?(:with) can't tell them apart: Active Support adds Object#with.)
      def with_redis(&block)
        @redis.respond_to?(:get) ? yield(@redis) : @redis.with(&block)
      end

      def redis_key(key)
        "#{@namespace}:#{key}"
      end
    end
  end
end
