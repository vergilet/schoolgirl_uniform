# frozen_string_literal: true

require "rails/generators"
require "rails/generators/migration"
require "rails/generators/active_record"

# rails generate schoolgirl_uniform:database_storage
module SchoolgirlUniform
  module Generators
    class DatabaseStorageGenerator < Rails::Generators::Base
      include Rails::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      def self.next_migration_number(dirname)
        ActiveRecord::Generators::Base.next_migration_number(dirname)
      end

      def create_migration_file
        migration_template "migrations/create_schoolgirl_uniform_drafts.rb.erb",
                           "db/migrate/create_schoolgirl_uniform_drafts.rb"
      end

      def show_cleanup_note
        return unless behavior == :invoke

        say <<~TEXT

          Expired drafts stay in the table until deleted. Run this daily, from cron or
          your job scheduler (e.g. Solid Queue: command: "SchoolgirlUniform.purge_expired_drafts"):

            bin/rails schoolgirl_uniform:purge_drafts
        TEXT
      end

      private

      def migration_version
        "[#{ActiveRecord::Migration.current_version}]"
      end
    end
  end
end
