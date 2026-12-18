# frozen_string_literal: true

require "global_id"

module SchoolgirlUniform
  # Turns what a form's #save! passed to finish_with into what the session can
  # keep (JSON values), and back. Records are kept as their GlobalID and loaded
  # again; hashes and arrays keep their shape; anything else is kept as its
  # JSON value, so strings, numbers and booleans come back as they were.
  module Result
    RECORD_KEY = "_schoolgirl_uniform_record"

    class << self
      # For the session. nil when there is nothing to keep: nil, or a record
      # that isn't saved.
      def dump(value)
        map(value) do |record|
          if record.respond_to?(:to_global_id) && !record_key(record).nil?
            { RECORD_KEY => record.to_global_id.to_s }
          else
            record_key(record)
          end
        end
      end

      # Back from the session, with records loaded again (nil if deleted
      # since) and hashes that take string or symbol keys.
      def load(dumped)
        indifferent(replace_records(dumped) { |gid| locate(gid) })
      end

      # For API clients: records as their ids.
      def for_json(value)
        map(value) { |record| record_key(record) }
      end

      # As 3.2's identifier was: records as their ids, and a single value as
      # its param ("42"). For the deprecated finished_identifier.
      def identifier(dumped)
        value = replace_records(dumped) { |gid| GlobalID.parse(gid)&.model_id }
        value.is_a?(Hash) || value.is_a?(Array) ? indifferent(value) : value&.to_param
      end

      private

      def map(value, &record)
        case value
        when Hash then value.to_h { |key, item| [key.to_s, map(item, &record)] }
        when Array then value.map { |item| map(item, &record) }
        else record?(value) ? yield(value) : value.as_json
        end
      end

      def replace_records(dumped, &record)
        case dumped
        when Hash
          return yield(dumped[RECORD_KEY]) if dumped.keys == [RECORD_KEY]

          dumped.transform_values { |item| replace_records(item, &record) }
        when Array then dumped.map { |item| replace_records(item, &record) }
        else dumped
        end
      end

      def record?(value)
        value.respond_to?(:to_global_id) || value.respond_to?(:to_model)
      end

      # The primary key, which find and find_by(id:) take (to_param may be a
      # slug). nil for a record that isn't saved.
      def record_key(record)
        key = record.respond_to?(:to_model) ? record.to_model.to_key : Array(record.id).presence
        key && (key.one? ? key.first : key)
      end

      def locate(gid)
        GlobalID::Locator.locate(gid)
      rescue *not_found_errors
        nil
      end

      def not_found_errors
        defined?(ActiveRecord::RecordNotFound) ? [ActiveRecord::RecordNotFound] : []
      end

      def indifferent(value)
        value.is_a?(Hash) ? value.with_indifferent_access : value
      end
    end
  end
end
