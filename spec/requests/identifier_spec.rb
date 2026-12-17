# frozen_string_literal: true

require "spec_helper"

RSpec.describe "The identifier passed from save! to finish" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def complete_survey
    post "/survey/first", survey_form: { name: "Ann" }
    post "/survey/second", survey_form: { age: 20 }
    post "/survey/contact-info", survey_form: { email: "ann@example.com" }
  end

  it "passes a record set with self.identifier= as its id" do
    complete_survey
    follow_redirect!
    expect(last_response.body).to include("Finished: Ann (ann@example.com)")
  end

  it "still accepts @identifier=" do
    post "/signup/account", signup_form: { email: "ann@example.com" }
    post "/signup/details", signup_form: { age: 20 }
    follow_redirect!
    expect(last_response.body).to eq("Signed up ann@example.com")
  end

  it "raises once the wizard is finished if save! set no identifier" do
    allow_any_instance_of(SurveyForm).to receive(:identifier).and_return(nil)
    complete_survey
    expect(User.count).to eq(1)

    get "/survey/finish" # the dummy app shows errors as a 500 page
    expect(last_response.status).to eq(500)
    error = last_request.env["action_dispatch.exception"]
    expect(error).to be_a(SchoolgirlUniform::IdentifierNotSet)
    expect(error.message).to match(/SurveyForm#save! set no identifier.*self\.identifier = user/)
  end

  it "is nil, without an error, for someone who hasn't finished the wizard" do
    get "/survey/finish"
    expect(URI(last_response.location).path).to eq("/survey")
  end

  it "keeps a hash's shape, with records in it as ids" do
    user = User.create!(email: "ann@example.com")
    result = { user: user, users: [user], plan: 3, note: "x", born: Date.new(2000, 1, 2) }
    allow_any_instance_of(ProfileForm).to receive(:identifier).and_return(result)

    header "Accept", "application/json"
    header "Content-Type", "application/json"
    post "/api/profile/account", JSON.generate(username: "ann", password: "secret")
    header "X-Wizard-Token", JSON.parse(last_response.body)["token"]
    post "/api/profile/interests", JSON.generate(tags: %w[ruby])

    expect(last_response.status).to eq(201)
    expect(JSON.parse(last_response.body)["identifier"])
      .to eq("user" => user.id.to_s, "users" => [user.id.to_s], "plan" => 3, "note" => "x", "born" => "2000-01-02")
  end
end
