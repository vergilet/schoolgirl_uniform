# frozen_string_literal: true

require "schoolgirl_uniform/storage/session"
require "schoolgirl_uniform/storage/cache"
require "schoolgirl_uniform/storage/redis"
require "schoolgirl_uniform/storage/encrypted"

module SchoolgirlUniform
  # Where answers are kept between steps. A store is any object with:
  #
  #   read(key)          # => the String written for key, or nil
  #   write(key, value)  # value is an encrypted, signed String
  #   delete(key)
  #
  # Except for :session, the session only holds a random token and the
  # answers live in the store, encrypted with a key derived from
  # secret_key_base, so the 4 KB cookie limit no longer applies.
  module Storage
    # Loaded on first use, so apps without Active Record never load it.
    autoload :Database, "schoolgirl_uniform/storage/database"

    def self.build(type, options = {}, session:)
      options = (options || {}).symbolize_keys
      return Session.new(session) if type.nil? || type == :session

      Encrypted.new(build_store(type, options))
    end

    def self.build_store(type, options)
      case type
      when :cache then Cache.new(**options)
      when :redis then Redis.new(**options)
      when :database, :active_record then Database.new(**options)
      when Class then type.new(**options)
      else
        return type if store?(type)

        raise ArgumentError, "Unknown SchoolgirlUniform storage #{type.inspect}: use :session, :cache, :redis, " \
                             ":database, or an object that responds to read, write and delete"
      end
    end

    def self.store?(object)
      %i[read write delete].all? { |name| object.respond_to?(name) }
    end
  end
end
