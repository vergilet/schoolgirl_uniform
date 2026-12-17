# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Wizard storage" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def session_cookie
    rack_mock_session.cookie_jar["_dummy_session"].to_s
  end

  context "with the database store" do
    let(:drafts) { SchoolgirlUniform::Storage::Database::Draft }

    def submit(step, attrs)
      post("/database-survey/#{step}", database_survey_form: attrs)
    end

    it "keeps answers in the table and deletes them once saved" do
      # Encrypted data is Base64, which has no spaces, so a name with a space
      # can't appear in it by chance (a bare "Ann" once did).
      submit(:first, name: "Ann Smith")
      expect(drafts.count).to eq(1)
      expect(drafts.last.data).to match(/\A[A-Za-z0-9+\/=-]+\z/)
      expect(drafts.last.data).not_to include("Ann Smith")

      submit(:second, age: 20)
      submit(:contact_info, email: "ann@example.com")
      expect(URI(last_response.location).path).to eq("/database-survey/finish")
      expect(drafts.count).to eq(0)
      expect(User.last.attributes).to include("name" => "Ann Smith", "age" => 20)
    end

    it "starts again when the draft has expired" do
      submit(:first, name: "Ann")
      drafts.update_all(updated_at: 2.hours.ago)

      get "/database-survey/second"
      expect(URI(last_response.location).path).to eq("/database-survey/first")
    end
  end

  context "with a custom store" do
    def submit(step, attrs)
      post("/custom-store-survey/#{step}", custom_store_survey_form: attrs)
    end

    it "keeps large answers out of the 4 KB session cookie" do
      long_name = "A" * 5_000
      submit(:first, name: long_name)
      expect(URI(last_response.location).path).to eq("/custom-store-survey/second")

      expect(HashStore.instance.keys.size).to eq(1)
      expect(HashStore.instance.read(HashStore.instance.keys.first)).not_to include(long_name)
      expect(session_cookie.bytesize).to be < 1_000

      follow_redirect!
      expect(last_response.status).to eq(200)
    end

    it "keys each visitor's answers separately" do
      submit(:first, name: "Ann")
      clear_cookies
      submit(:first, name: "Bea")

      expect(HashStore.instance.keys.size).to eq(2)
      get "/custom-store-survey/second"
      expect(last_response.status).to eq(200)
    end
  end
end
