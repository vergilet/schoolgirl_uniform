# frozen_string_literal: true

module SchoolgirlUniform
  module Storage
    # Keeps answers in an ActiveSupport cache: Rails.cache by default, so it
    # follows your cache store (Redis, Memcached, Solid Cache, ...).
    #
    #   wizard_storage :cache, expires_in: 2.hours
    #   wizard_storage :cache, cache: ActiveSupport::Cache::RedisCacheStore.new(url: ENV["REDIS_URL"])
    class Cache
      def initialize(cache: Rails.cache, expires_in: 1.day, namespace: "schoolgirl_uniform")
        if cache.nil? || cache.is_a?(ActiveSupport::Cache::NullStore)
          raise ArgumentError, "SchoolgirlUniform :cache storage needs a real cache store, but the cache is " \
                               "#{cache.class.name || 'nil'} (in development, run `bin/rails dev:cache`)"
        end

        @cache = cache
        @expires_in = expires_in
        @namespace = namespace
      end

      def read(key)
        @cache.read(cache_key(key))
      end

      def write(key, value)
        @cache.write(cache_key(key), value, expires_in: @expires_in)
      end

      def delete(key)
        @cache.delete(cache_key(key))
      end

      private

      def cache_key(key)
        "#{@namespace}:#{key}"
      end
    end
  end
end
