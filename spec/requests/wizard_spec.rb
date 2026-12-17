# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Wizard requests" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def submit(step, attrs = {})
    post "/survey/#{step}", survey_form: attrs
  end

  def redirected_to
    URI(last_response.location).request_uri
  end

  def complete_wizard(name: "Ann", age: 20, email: "ann@example.com")
    submit(:first, name: name)
    submit(:second, age: age)
    submit(:contact_info, email: email)
  end

  it "walks through every step inside the app layout and finishes" do
    get "/survey"
    expect(redirected_to).to eq("/survey/first")

    follow_redirect!
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('data-layout="application"', "Who", "Age", "Contact", 'name="survey_form[name]"')
    expect(last_response.body).not_to include(">Back</a>")

    submit(:first, name: "Ann")
    expect(last_response.status).to eq(303)
    expect(redirected_to).to eq("/survey/second")

    follow_redirect!
    expect(last_response.body).to include('href="/survey/first">Back', 'action="/survey/second"')

    submit(:second, age: 20)
    submit(:contact_info, email: "ann@example.com")
    expect(last_response.status).to eq(303)
    expect(redirected_to).to eq("/survey/finish")

    follow_redirect!
    expect(last_response.body).to include("Finished: Ann (ann@example.com)")
    expect(User.count).to eq(1)
  end

  it "loads the form only for the wizard's own actions" do
    expect(SurveyForm).not_to receive(:new)
    get "/survey/finish" # nothing finished yet: the app's finish redirects to the start
    expect(last_response).to be_redirect
  end

  it "re-renders an invalid step with 422 so Turbo shows the errors" do
    submit(:first, name: "")
    expect(last_response.status).to eq(422)
    expect(last_response.body).to include("Name can&#39;t be blank")
  end

  it "does not open a step before the earlier ones are valid" do
    get "/survey/contact-info"
    expect(redirected_to).to eq("/survey/first")

    submit(:contact_info, email: "ann@example.com")
    expect(last_response.status).to eq(303)
    expect(redirected_to).to eq("/survey/first")
    expect(User.count).to eq(0)
  end

  it "ignores a submitted step param" do
    submit(:first, step: "contact_info", name: "Ann")
    expect(redirected_to).to eq("/survey/second")
  end

  it "validates every step again before saving" do
    submit(:first, name: "Ann")
    submit(:second, age: 20)
    submit(:contact_info, age: 5, email: "ann@example.com") # tampered earlier answer
    expect(last_response.status).to eq(422)
    expect(last_response.body).to include('name="survey_form[age]"', 'action="/survey/second"')
    expect(User.count).to eq(0)
  end

  it "shows record errors raised while saving" do
    User.create!(email: "ann@example.com")
    complete_wizard
    expect(last_response.status).to eq(422)
    expect(last_response.body).to include("Email has already been taken")
  end

  it "does not reveal another user's result" do
    complete_wizard
    clear_cookies

    get "/survey/finish", identifier: User.last.id
    expect(redirected_to).to eq("/survey")
  end

  it "clears the answers once finished" do
    complete_wizard
    get "/survey/contact-info"
    expect(redirected_to).to eq("/survey/first")
  end

  it "resumes at the furthest step the user may open" do
    submit(:first, name: "Ann")
    get "/survey"
    expect(redirected_to).to eq("/survey/second")
  end

  it "lets users go back, change an answer and keep the rest" do
    submit(:first, name: "Ann")
    submit(:second, age: 20)

    get "/survey/first"
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('value="Ann"')

    submit(:first, name: "Bea")
    expect(redirected_to).to eq("/survey/second")
    get "/survey/contact-info"
    expect(last_response.status).to eq(200)

    submit(:contact_info, email: "bea@example.com")
    expect(User.last.attributes).to include("name" => "Bea", "age" => 20)
  end

  it "accepts the underscore form of a step name" do
    submit(:first, name: "Ann")
    submit(:second, age: 20)
    get "/survey/contact_info"
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('action="/survey/contact-info"')
  end

  it "redirects unknown steps" do
    get "/survey/nope"
    expect(redirected_to).to eq("/survey/first")
  end

  it "handles a POST without form params or a session" do
    post "/survey/first"
    expect(last_response.status).to eq(422)

    post "/survey/first", survey_form: "not-a-hash"
    expect(last_response.status).to eq(422)
  end
end
