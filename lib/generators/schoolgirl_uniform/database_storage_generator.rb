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

      private

      def migration_version
        "[#{ActiveRecord::Migration.current_version}]"
      end
    end
  end
end
