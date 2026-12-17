# frozen_string_literal: true

module SchoolgirlUniform
  module Storage
    # Wraps a store so it only ever sees encrypted, signed strings. Used for
    # every store except the session (whose cookie is already encrypted), so
    # answers such as passwords are not readable in Redis, a cache or a table.
    class Encrypted
      PURPOSE = "schoolgirl_uniform/storage"

      attr_reader :store

      def initialize(store, encryptor: self.class.default_encryptor)
        @store = store
        @encryptor = encryptor
      end

      def self.default_encryptor
        key = Rails.application.key_generator.generate_key(PURPOSE, ActiveSupport::MessageEncryptor.key_len)
        ActiveSupport::MessageEncryptor.new(key, serializer: :json)
      end

      def read(key)
        payload = @store.read(key)
        payload && @encryptor.decrypt_and_verify(payload, purpose: PURPOSE)
      rescue ActiveSupport::MessageEncryptor::InvalidMessage, ActiveSupport::MessageVerifier::InvalidSignature
        nil
      end

      def write(key, data)
        @store.write(key, @encryptor.encrypt_and_sign(data, purpose: PURPOSE))
      end

      def delete(key)
        @store.delete(key)
      end
    end
  end
end
