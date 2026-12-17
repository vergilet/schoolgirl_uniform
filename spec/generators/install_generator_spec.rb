# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "rails/generators"
require "generators/schoolgirl_uniform/install_generator"

RSpec.describe SchoolgirlUniform::Generators::InstallGenerator do
  around do |example|
    Dir.mktmpdir do |dir|
      @root = dir
      FileUtils.mkdir_p(File.join(dir, "config"))
      File.write(File.join(dir, "config/routes.rb"), "Rails.application.routes.draw do\nend\n")
      example.run
    end
  end

  def generated(path) = File.read(File.join(@root, path))

  before do
    described_class.start(["CatgirlsSurvey", "--quiet"], destination_root: @root)
  end

  it "creates the form, controller and views" do
    %w[
      app/forms/catgirls_survey_form.rb
      app/controllers/catgirls_survey_controller.rb
      app/views/catgirls_survey/show.html.erb
      app/views/catgirls_survey/finish.html.erb
      app/views/catgirls_survey/_wizard.html.erb
      app/views/catgirls_survey/_form_errors.html.erb
      app/views/catgirls_survey/steps/_first.html.erb
      app/views/catgirls_survey/steps/_second.html.erb
      app/views/catgirls_survey/steps/_third.html.erb
    ].each { |path| expect(File).to exist(File.join(@root, path)), path }

    expect(generated("app/forms/catgirls_survey_form.rb")).to start_with("class CatgirlsSurveyForm\n")
    expect(generated("app/controllers/catgirls_survey_controller.rb"))
      .to start_with("class CatgirlsSurveyController < ApplicationController\n  include SchoolgirlUniform::Wizard")
  end

  it "generates valid Ruby and ERB" do
    %w[app/forms/catgirls_survey_form.rb app/controllers/catgirls_survey_controller.rb config/routes.rb].each do |path|
      expect { RubyVM::InstructionSequence.compile(generated(path)) }.not_to raise_error
    end
    Dir[File.join(@root, "app/views/**/*.erb")].each do |path|
      expect { RubyVM::InstructionSequence.compile(ActionView::Template::Handlers::ERB::Erubi.new(File.read(path)).src) }
        .not_to raise_error
    end
  end

  it "adds the routes" do
    routes = generated("config/routes.rb")
    expect(routes).to include("resource :catgirls_survey, controller: 'catgirls_survey', only: :show do")
    expect(routes).to include("match ':step', action: :current, via: [:get, :post], as: :step, format: false")
  end
end
