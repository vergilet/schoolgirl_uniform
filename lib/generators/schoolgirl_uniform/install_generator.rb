# frozen_string_literal: true

require "rails/generators/named_base"

# rails generate schoolgirl_uniform:install CatgirlsSurvey
module SchoolgirlUniform
  module Generators
    class InstallGenerator < Rails::Generators::NamedBase
      source_root File.expand_path("templates", __dir__)

      def create_files
        copy_file "wizard.html.erb", "app/views/#{file_name}/_wizard.html.erb"
        copy_file "form_errors.html.erb", "app/views/#{file_name}/_form_errors.html.erb"
        copy_file "show.html.erb", "app/views/#{file_name}/show.html.erb"
        copy_file "finish.html.erb", "app/views/#{file_name}/finish.html.erb"
        copy_file "steps/first.html.erb", "app/views/#{file_name}/steps/_first.html.erb"
        copy_file "steps/second.html.erb", "app/views/#{file_name}/steps/_second.html.erb"
        copy_file "steps/third.html.erb", "app/views/#{file_name}/steps/_third.html.erb"
        template "forms/template_form.rb.erb", "app/forms/#{file_name}_form.rb"
        template "controllers/template_controller.rb.erb", "app/controllers/#{file_name}_controller.rb"
      end

      def setup_routes
        route <<~ROUTE
          resource :#{file_name}, controller: '#{file_name}', only: :show do
            get :finish
            match ':step', action: :current, via: [:get, :post], as: :step, format: false
          end
        ROUTE
      end
    end
  end
end
