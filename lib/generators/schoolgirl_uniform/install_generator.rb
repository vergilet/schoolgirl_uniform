# frozen_string_literal: true

require "rails/generators/named_base"

# rails generate schoolgirl_uniform:install CatgirlsSurvey
# rails generate schoolgirl_uniform:install Signup --api
module SchoolgirlUniform
  module Generators
    class InstallGenerator < Rails::Generators::NamedBase
      source_root File.expand_path("templates", __dir__)

      # Rails turns --api on by default in API-only apps (config.api_only).
      class_option :api, type: :boolean,
                         desc: "Generate a JSON API wizard (no views) at /api/NAME"

      def check_name
        return if class_path.empty?

        raise Thor::Error, "schoolgirl_uniform:install takes a plain name such as CatgirlsSurvey, not " \
                           "#{class_name}: namespaced wizards aren't generated. Use --api for an API wizard."
      end

      def create_form
        template "forms/template_form.rb.erb", "app/forms/#{file_name}_form.rb"
      end

      def create_controller
        if api?
          template "controllers/api_controller.rb.erb", "app/controllers/api/#{file_name}_controller.rb"
        else
          template "controllers/template_controller.rb.erb", "app/controllers/#{file_name}_controller.rb"
        end
      end

      def create_views
        return if api?

        copy_file engine_view("_wizard.html.erb"), "app/views/#{file_name}/_wizard.html.erb"
        copy_file engine_view("_form_errors.html.erb"), "app/views/#{file_name}/_form_errors.html.erb"
        copy_file engine_view("show.html.erb"), "app/views/#{file_name}/show.html.erb"
        copy_file "finish.html.erb", "app/views/#{file_name}/finish.html.erb"
        copy_file "steps/first.html.erb", "app/views/#{file_name}/steps/_first.html.erb"
        copy_file "steps/second.html.erb", "app/views/#{file_name}/steps/_second.html.erb"
        copy_file "steps/third.html.erb", "app/views/#{file_name}/steps/_third.html.erb"
        copy_file "schoolgirl_uniform.css", "app/assets/stylesheets/schoolgirl_uniform.css"
      end

      def setup_routes
        if api?
          route <<~ROUTE, namespace: :api
            resource :#{file_name}, path: '#{file_name.dasherize}', controller: '#{file_name}', only: :show do
              match ':step', action: :current, via: [:get, :post], as: :step, format: false
            end
          ROUTE
        else
          route <<~ROUTE
            resource :#{file_name}, path: '#{file_name.dasherize}', controller: '#{file_name}', only: :show do
              get :finish
              match ':step', action: :current, via: [:get, :post], as: :step, format: false
            end
          ROUTE
        end
      end

      # API wizards keep answers in the database: the session isn't there for
      # API clients, and the cache is off in development by default.
      def create_drafts_migration
        return unless api?
        return if Dir.glob(File.join(destination_root, "db/migrate/*_create_schoolgirl_uniform_drafts.rb")).any?

        require "generators/schoolgirl_uniform/database_storage_generator"
        invoke DatabaseStorageGenerator, []
      end

      def show_next_steps
        return unless api? && behavior == :invoke

        say <<~TEXT

          Next: run bin/rails db:migrate, start the server and try:

            curl -H 'Accept: application/json' http://localhost:3000/api/#{file_name.dasherize}

          Send the "token" from the response back in an X-Wizard-Token header.
          See https://github.com/vergilet/schoolgirl_uniform/wiki/6.-JSON-API
        TEXT
      end

      private

      def api?
        options[:api]
      end

      # In API-only apps ApplicationController is an API controller already.
      def api_parent_class
        api_only = defined?(Rails.application) && Rails.application&.config&.api_only
        api_only ? "ApplicationController" : "ActionController::API"
      end

      # The engine's default views are the single source for these templates.
      def engine_view(name)
        File.expand_path("../../../app/views/schoolgirl_uniform/wizard/#{name}", __dir__)
      end
    end
  end
end
