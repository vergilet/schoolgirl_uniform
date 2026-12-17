# frozen_string_literal: true

module SchoolgirlUniform
  module Storage
    # Keeps answers in the Rails session (the default). With the cookie store
    # the whole session is limited to 4 KB.
    class Session
      def initialize(session)
        @session = session
      end

      def read(key)
        @session[key].presence
      end

      def write(key, data)
        @session[key] = data
      end

      def delete(key)
        @session.delete(key)
      end
    end
  end
end
