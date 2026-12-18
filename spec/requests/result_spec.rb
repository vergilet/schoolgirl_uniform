# frozen_string_literal: true

require "spec_helper"

RSpec.describe "The result passed from save! to finish" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def complete_survey
    post "/survey/first", survey_form: { name: "Ann" }
    post "/survey/second", survey_form: { age: 20 }
    post "/survey/contact-info", survey_form: { email: "ann@example.com" }
  end

  def finish_error
    get "/survey/finish" # the dummy app shows errors as a 500 page
    expect(last_response.status).to eq(500)
    last_request.env["action_dispatch.exception"]
  end

  it "gives finish the record passed to finish_with, loaded again" do
    complete_survey
    follow_redirect!
    expect(last_response.body).to include("Finished: Ann (ann@example.com)")
  end

  it "works without Active Job, which usually sets up GlobalID" do
    expect(defined?(ActiveJob::Base)).to be_nil
    complete_survey
    follow_redirect!
    expect(last_response.status).to eq(200)
  end

  it "finds a record by its GlobalID, not by to_param, which may be a slug" do
    user = User.create!(name: "Slug", email: "slug@example.com")
    user.define_singleton_method(:to_param) do
      "slug-user"
    end
    allow_any_instance_of(SurveyForm).to receive(:finished_with).and_return(user)
    complete_survey

    get "/survey/finish"
    expect(last_response.body).to include("Finished: Slug (slug@example.com)")
  end

  it "is nil, so finish can send the user back, when the record was deleted since" do
    complete_survey
    User.delete_all

    get "/survey/finish"
    expect(URI(last_response.location).path).to eq("/survey")
  end

  it "raises once the wizard is finished if save! didn't call finish_with" do
    allow_any_instance_of(SurveyForm).to receive(:finished_with).and_return(nil)
    complete_survey
    expect(User.count).to eq(1)

    error = finish_error
    expect(error).to be_a(SchoolgirlUniform::ResultNotSet)
    expect(error.message).to match(/SurveyForm#save! didn't call finish_with.*e\.g\. finish_with user/)
  end

  it "says so when save! passes a record that wasn't saved" do
    allow_any_instance_of(SurveyForm).to receive(:finished_with).and_return(User.new)
    complete_survey

    expect(finish_error.message).to include("a record that wasn't saved")
  end

  it "keeps IdentifierNotSet, 3.2's name, rescuable" do
    expect(SchoolgirlUniform::IdentifierNotSet).to be(SchoolgirlUniform::ResultNotSet)
  end

  it "is nil, without an error, for someone who hasn't finished the wizard" do
    get "/survey/finish"
    expect(URI(last_response.location).path).to eq("/survey")
  end

  it "sends API clients the result with records as ids, and identifier as in 3.2" do
    user = User.create!(email: "ann@example.com")
    result = { user: user, users: [user], plan: 3, note: "x", born: Date.new(2000, 1, 2) }
    allow_any_instance_of(ProfileForm).to receive(:finished_with).and_return(result)

    header "Accept", "application/json"
    header "Content-Type", "application/json"
    post "/api/profile/account", JSON.generate(username: "ann", password: "secret")
    header "X-Wizard-Token", JSON.parse(last_response.body)["token"]
    post "/api/profile/interests", JSON.generate(tags: %w[ruby])

    expect(last_response.status).to eq(201)
    body = JSON.parse(last_response.body)
    expect(body["result"])
      .to eq("user" => user.id, "users" => [user.id], "plan" => 3, "note" => "x", "born" => "2000-01-02")
    expect(body["identifier"])
      .to eq("user" => user.id.to_s, "users" => [user.id.to_s], "plan" => 3, "note" => "x", "born" => "2000-01-02")
  end

  describe "deprecated 3.2 ways" do
    before { allow(SchoolgirlUniform.deprecator).to receive(:warn) }

    it "still reads an identifier set with @identifier =, with a warning" do
      form = SurveyForm.new
      form.instance_variable_set(:@identifier, 42)
      expect(form.finished_with).to eq(42)
      expect(SchoolgirlUniform.deprecator).to have_received(:warn).with(/Setting identifier .* deprecated.*finish_with/)
    end

    it "leaves a form field named identifier alone" do
      form_class = Class.new do
        include SchoolgirlUniform::Uniformable
        step(:login) { attribute :identifier, :string }
      end
      form = form_class.new(identifier: "ann@example.com")
      form.finish_with(:done)
      expect(form.finished_with).to eq(:done)
      expect(form.identifier).to eq("ann@example.com")
    end

    it "still answers finished_identifier with ids, with a warning" do
      complete_survey
      controller = SurveyController.new
      allow(controller).to receive(:session).and_return(last_request.env["rack.session"])

      expect(controller.send(:finished_identifier)).to eq(User.last.id.to_s)
      expect(SchoolgirlUniform.deprecator).to have_received(:warn).with(/finished_identifier is deprecated/)
    end

    it "reads what a wizard finished with 3.2 kept in the session with finished_identifier only" do
      controller = SurveyController.new
      session = { "survey_form_identifier" => { "user_id" => 7 } }
      allow(controller).to receive(:session).and_return(session)

      expect(controller.send(:finished_identifier)[:user_id]).to eq(7)
      expect(controller.send(:finished_result)).to be_nil # an id, but of which model?

      session["survey_form_identifier"] = false
      expect { controller.send(:finished_identifier) }.to raise_error(SchoolgirlUniform::ResultNotSet)
    end
  end
end
