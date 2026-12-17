# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Wizard with per-step fields (HTML)" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def submit(step, attrs)
    post("/profile/#{step}", profile_form: attrs)
  end

  before { ProfileForm.last_saved = nil }

  it "shows step descriptions and passes a hash identifier to finish" do
    get "/profile/account"
    expect(last_response.body).to include("How you sign in")

    submit(:account, username: "ann", password: "secret")
    submit(:interests, tags: %w[ruby])
    follow_redirect!
    expect(last_response.body).to eq("Saved profile ann")
  end

  it "accepts only the current step's fields" do
    submit(:account, username: "ann", password: "secret")
    submit(:interests, tags: %w[ruby], username: "") # username isn't an interests field
    expect(URI(last_response.location).path).to eq("/profile/finish")
    expect(ProfileForm.last_saved).to include("username" => "ann", "tags" => %w[ruby])
  end

  it "keeps a sensitive field when it is resubmitted blank" do
    submit(:account, username: "ann", password: "secret")
    get "/profile/account"
    expect(last_response.body).not_to include("secret")

    submit(:account, username: "bea", password: "")
    expect(URI(last_response.location).path).to eq("/profile/interests")
    submit(:interests, tags: %w[ruby])
    expect(ProfileForm.last_saved).to include("username" => "bea", "password" => "secret")
  end

  it "accepts arrays and hashes for fields that receive them" do
    submit(:account, username: "ann", password: "secret")
    get "/profile/interests"
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('value="ruby"', 'name="profile_form[settings][theme]"')

    submit(:interests, tags: %w[ruby rails], settings: { theme: "dark" })
    expect(ProfileForm.last_saved).to include("tags" => %w[ruby rails], "settings" => { "theme" => "dark" })
  end

  it "replaces a hash field as a whole, so removed keys are gone" do
    submit(:account, username: "ann", password: "secret")
    submit(:interests, settings: { theme: "dark", lang: "en" }) # no tags: invalid, answers are kept
    submit(:interests, settings: { theme: "light" })            # still no tags; lang removed
    expect(last_response.status).to eq(422)

    submit(:interests, tags: %w[ruby]) # settings come from the stored answers
    expect(ProfileForm.last_saved["settings"]).to eq("theme" => "light")
  end

  it "translates the buttons" do
    I18n.backend.store_translations(:en, schoolgirl_uniform: { next: "Weiter" })
    get "/profile/account"
    expect(last_response.body).to include('value="Weiter"')
  ensure
    I18n.backend.reload!
  end
end
