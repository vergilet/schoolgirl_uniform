# frozen_string_literal: true

ENV["RAILS_ENV"] = "test"

require "fileutils"

DUMMY_ROOT = File.expand_path("dummy", __dir__)
FileUtils.mkdir_p(File.join(DUMMY_ROOT, "tmp"))
test_db = File.join(DUMMY_ROOT, "tmp", "test.sqlite3")
FileUtils.rm_f(test_db)
ENV["DATABASE_URL"] = "sqlite3:#{test_db}"

require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"
require "rack/test"
require "schoolgirl_uniform"

module Dummy
  class Application < Rails::Application
    config.load_defaults Rails::VERSION::STRING.to_f
    config.root = DUMMY_ROOT
    config.eager_load = true # surfaces autoloading/naming errors, as in production
    config.secret_key_base = "a" * 64
    config.logger = Logger.new(nil)
    config.hosts.clear
    config.action_controller.allow_forgery_protection = false
    config.active_support.deprecation = :raise
  end
end

Rails.application.initialize!

ActiveRecord::Schema.verbose = false
ActiveRecord::Schema.define do
  create_table :users, force: true do |t|
    t.string :name
    t.integer :age
    t.string :email
  end

  create_table :schoolgirl_uniform_drafts, force: true do |t|
    t.string :key, null: false, index: { unique: true }
    t.text :data, null: false
    t.timestamps
    t.index :updated_at
  end
end

RSpec.configure do |config|
  config.example_status_persistence_file_path = ".rspec_status"
  config.disable_monkey_patching!
  config.expect_with(:rspec) { |c| c.syntax = :expect }

  config.after do
    User.delete_all
    SchoolgirlUniform::Storage::Database::Draft.delete_all
    HashStore.instance.clear
  end
end
