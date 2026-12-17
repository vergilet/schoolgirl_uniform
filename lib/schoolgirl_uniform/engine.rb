# frozen_string_literal: true

require "rails"

module SchoolgirlUniform
  class Engine < ::Rails::Engine
    initializer "schoolgirl_uniform.deprecator" do |app|
      app.deprecators[:schoolgirl_uniform] = SchoolgirlUniform.deprecator
    end
  end
end
