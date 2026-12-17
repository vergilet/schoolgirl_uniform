# frozen_string_literal: true

source "https://rubygems.org"

gemspec

rails_version = ENV.fetch("RAILS_VERSION", "8.1")

gem "rails", "~> #{rails_version}.0"
gem "sqlite3", Gem::Version.new(rails_version) >= Gem::Version.new("7.2") ? ">= 2.1" : "~> 1.4"

gem "rake", "~> 13.0"
gem "redis", "~> 5.0" # for the Redis store spec, which runs when REDIS_URL is set
gem "rspec", "~> 3.13"
