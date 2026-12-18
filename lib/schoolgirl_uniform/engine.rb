# frozen_string_literal: true

require "rails"
require "global_id/railtie" # GlobalIDs for records in results, also in apps without Active Job

module SchoolgirlUniform
  class Engine < ::Rails::Engine
    initializer "schoolgirl_uniform.deprecator" do |app|
      app.deprecators[:schoolgirl_uniform] = SchoolgirlUniform.deprecator
    end
  end
end
