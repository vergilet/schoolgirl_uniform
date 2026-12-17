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

  def generated(path)
    File.read(File.join(@root, path))
  end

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
      app/assets/stylesheets/schoolgirl_uniform.css
    ].each { |path| expect(File).to exist(File.join(@root, path)), path }

    expect(generated("app/forms/catgirls_survey_form.rb")).to start_with("class CatgirlsSurveyForm\n")
    expect(generated("app/controllers/catgirls_survey_controller.rb"))
      .to start_with("class CatgirlsSurveyController < ApplicationController\n  include SchoolgirlUniform::Wizard")
  end

  it "generates a form that works as declared" do
    source = generated("app/forms/catgirls_survey_form.rb").sub("class CatgirlsSurveyForm", "class GeneratedSurveyForm")
    Object.class_eval(source)
    form_class = GeneratedSurveyForm

    expect(form_class.steps).to eq(%w[first second third])
    expect(form_class.step_title("second")).to eq("Personal Details")
    expect(form_class.attributes_for_step("first")).to eq(%w[username password])
    expect(form_class.sensitive_attribute_names).to eq(%w[password])

    first = form_class.new(step: "first", username: "ann@x", password: "pw")
    expect(first).not_to be_valid
    expect(first.errors.full_messages).to contain_exactly(
      "Username cannot contain @, # or ?", "Password is too short (minimum is 3 characters)"
    )

    second = form_class.new(step: "second", date_of_birth: 10.years.ago.to_date)
    expect(second).not_to be_valid
    expect(second.errors.full_messages).to eq(["Date of birth must show you are 18 or older"])
    expect(form_class.new(step: "second", date_of_birth: 30.years.ago.to_date)).to be_valid

    third = form_class.new(step: "third", email: "not-an-email", phone_number: "12")
    expect(third).not_to be_valid
    expect(third.errors.attribute_names).to contain_exactly(:email, :phone_number)
    expect(form_class.new(step: "third", email: "ann@example.com", phone_number: "+4712345678")).to be_valid
  ensure
    Object.send(:remove_const, :GeneratedSurveyForm) if defined?(GeneratedSurveyForm)
  end

  it "generates a finish page that renders" do
    html = ApplicationController.render(inline: generated("app/views/catgirls_survey/finish.html.erb"))
    expect(html).to include("Thank you!", '<a href="/">Back to home</a>')
    expect(html).not_to include("link_to")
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

  it "copies the engine's default views and keeps styles out of them" do
    engine_show = File.read(File.expand_path("../../app/views/schoolgirl_uniform/wizard/show.html.erb", __dir__))
    expect(generated("app/views/catgirls_survey/show.html.erb")).to eq(engine_show)
    expect(Dir[File.join(@root, "app/views/**/*.erb")].map { |f| File.read(f) }.join).not_to include("<style")
    expect(generated("app/assets/stylesheets/schoolgirl_uniform.css").scan(/^[^\s\/*}][^{}]*\{/))
      .to all(start_with(":where(.su-wizard)"))
  end

  it "adds the routes" do
    routes = generated("config/routes.rb")
    expect(routes).to include("resource :catgirls_survey, path: 'catgirls-survey', controller: 'catgirls_survey', only: :show do")
    expect(routes).to include("match ':step', action: :current, via: [:get, :post], as: :step, format: false")
  end
end

RSpec.describe "schoolgirl_uniform:database_storage generator" do
  require "generators/schoolgirl_uniform/database_storage_generator"

  it "creates the drafts table migration" do
    Dir.mktmpdir do |dir|
      SchoolgirlUniform::Generators::DatabaseStorageGenerator.start(["--quiet"], destination_root: dir)
      migration = Dir[File.join(dir, "db/migrate/*_create_schoolgirl_uniform_drafts.rb")].first
      expect(migration).not_to be_nil

      source = File.read(migration)
      expect { RubyVM::InstructionSequence.compile(source) }.not_to raise_error
      expect(source).to include("ActiveRecord::Migration[#{ActiveRecord::Migration.current_version}]",
                                "create_table :schoolgirl_uniform_drafts")

      expect { SchoolgirlUniform::Generators::DatabaseStorageGenerator.start([], destination_root: Dir.mktmpdir) }
        .to output(/bin\/rails schoolgirl_uniform:purge_drafts/).to_stdout
    end
  end
end

RSpec.describe "schoolgirl_uniform:install --api" do
  around do |example|
    Dir.mktmpdir do |dir|
      @root = dir
      FileUtils.mkdir_p(File.join(dir, "config"))
      File.write(File.join(dir, "config/routes.rb"), "Rails.application.routes.draw do\nend\n")
      example.run
    end
  end

  def generated(path)
    File.read(File.join(@root, path))
  end

  def generate(*args)
    SchoolgirlUniform::Generators::InstallGenerator.start(["Signup", "--quiet", *args], destination_root: @root)
  end

  it "creates the form, an API controller, namespaced routes and the drafts migration, without views" do
    generate("--api")

    expect(File).to exist(File.join(@root, "app/forms/signup_form.rb"))
    controller = generated("app/controllers/api/signup_controller.rb")
    expect(controller).to include("class Api::SignupController < ActionController::API",
                                  "wizard_storage :database", "SignupForm\n")
    expect { RubyVM::InstructionSequence.compile(controller) }.not_to raise_error
    expect(Dir[File.join(@root, "app/views/**/*")]).to be_empty
    expect(File).not_to exist(File.join(@root, "app/assets/stylesheets/schoolgirl_uniform.css"))

    routes = generated("config/routes.rb")
    expect(routes).to include("namespace :api do", "resource :signup, path: 'signup', controller: 'signup', only: :show do")
    expect(routes).not_to include("get :finish")
    expect { RubyVM::InstructionSequence.compile(routes) }.not_to raise_error
    expect(Dir[File.join(@root, "db/migrate/*_create_schoolgirl_uniform_drafts.rb")].size).to eq(1)
  end

  it "doesn't add the drafts migration twice" do
    generate("--api")
    SchoolgirlUniform::Generators::InstallGenerator.start(["Order", "--quiet", "--api"], destination_root: @root)
    expect(Dir[File.join(@root, "db/migrate/*_create_schoolgirl_uniform_drafts.rb")].size).to eq(1)
    expect(generated("config/routes.rb").scan("namespace :api do").size).to eq(1)
  end

  it "refuses namespaced names instead of generating files Rails can't load" do
    expect { SchoolgirlUniform::Generators::InstallGenerator.new(["Admin::Survey"], {}, destination_root: @root).invoke_all }
      .to raise_error(Thor::Error, /plain name/)
    expect(Dir[File.join(@root, "app/**/*")]).to be_empty
  end

  it "uses Rails' own --api option, which API-only apps turn on by default" do
    expect(SchoolgirlUniform::Generators::InstallGenerator.class_options[:api].default)
      .to eq(Rails::Generators.options[:rails][:api])
  end

  it "inherits from ApplicationController in API-only apps" do
    allow(Rails.application.config).to receive(:api_only).and_return(true)
    generate("--api")
    expect(generated("app/controllers/api/signup_controller.rb")).to include("class Api::SignupController < ApplicationController")
  end

  it "generates a controller that serves the wizard" do
    generate("--api")
    source = generated("app/controllers/api/signup_controller.rb")
             .sub("Api::SignupController", "GeneratedApiController")
             .sub("wizard_storage :database, expires_in: 1.day", "wizard_storage HashStore.instance")
             .sub("SignupForm\n", "ProfileForm\n")
    Object.class_eval(source)

    Rails.application.routes.draw do
      resource :generated_api, controller: "generated_api", only: :show do
        match ":step", action: :current, via: [:get, :post], as: :step, format: false
      end
    end
    session = ActionDispatch::Integration::Session.new(Rails.application)
    session.get "/generated_api", headers: { "Accept" => "application/json" }
    expect(session.response.status).to eq(200)
    expect(JSON.parse(session.response.body)).to include("step" => "account", "token" => a_string_matching(/\A[\w-]{40,}\z/))
  ensure
    Object.send(:remove_const, :GeneratedApiController) if defined?(GeneratedApiController)
    Rails.application.reload_routes!
  end
end
