# frozen_string_literal: true

module SchoolgirlUniform
  module Storage
    # Keeps answers in the schoolgirl_uniform_drafts table. Create it with
    # `bin/rails generate schoolgirl_uniform:database_storage`.
    #
    #   wizard_storage :database, expires_in: 7.days
    #
    # Expired drafts are ignored when read, but stay in the table until
    # deleted: run SchoolgirlUniform.purge_expired_drafts regularly.
    class Database
      DEFAULT_EXPIRES_IN = 1.day

      class Draft < ::ActiveRecord::Base
        self.table_name = "schoolgirl_uniform_drafts"
      end

      def initialize(model: Draft, expires_in: DEFAULT_EXPIRES_IN)
        @model = model
        @expires_in = expires_in
      end

      def read(key)
        draft = @model.find_by(key: key)
        return if draft.nil? || expired?(draft)

        draft.data
      end

      def write(key, value)
        draft = @model.find_or_initialize_by(key: key)
        draft.data = value
        draft.updated_at = Time.current
        draft.save!
      rescue ::ActiveRecord::RecordNotUnique
        retry
      end

      def delete(key)
        @model.where(key: key).delete_all
      end

      # Deletes the drafts older than expires_in. Prefer
      # SchoolgirlUniform.purge_expired_drafts, which uses the longest
      # expires_in your wizards are configured with.
      def purge_expired
        return 0 unless @expires_in

        @model.where(updated_at: ...@expires_in.ago).delete_all
      end

      private

      def expired?(draft)
        @expires_in && draft.updated_at < @expires_in.ago
      end
    end
  end
end
