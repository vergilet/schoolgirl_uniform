# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Wizard JSON API" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def json
    JSON.parse(last_response.body)
  end

  def api(method, path, body = nil, token: @token)
    header "Accept", "application/json"
    header "Content-Type", "application/json"
    header "X-Wizard-Token", token if token
    send(method, path, body && JSON.generate(body))
    @token = json["token"] if last_response.content_type.to_s.include?("json") && json["token"]
  end

  before { ProfileForm.last_saved = nil }

  context "with an ActionController::API controller and a token" do
    it "walks through the steps and returns the result" do
      api :get, "/api/profile"
      expect(last_response.status).to eq(200)
      expect(json).to include("step" => "account", "previous_step" => nil, "next_step" => "interests",
                              "fields" => %w[username password])
      expect(json["steps"]).to eq([
        { "name" => "account", "title" => "Account", "description" => "How you sign in",
          "path" => "/api/profile/account", "reachable" => true },
        { "name" => "interests", "title" => "Interests", "description" => nil,
          "path" => "/api/profile/interests", "reachable" => false }
      ])
      expect(@token).to match(SchoolgirlUniform::Wizard::TOKEN_FORMAT)

      api :post, "/api/profile/account", { username: "ann", password: "secret" }
      expect(last_response.status).to eq(200)
      expect(json["step"]).to eq("interests")
      expect(json["attributes"]).to include("username" => "ann")
      expect(json["attributes"]).not_to have_key("password")

      api :post, "/api/profile/interests", { api_profile_form: { tags: %w[ruby] } }
      expect(last_response.status).to eq(201)
      expect(json).to eq("finished" => true, "result" => { "username" => "ann", "kind" => "profile" },
                         "identifier" => { "username" => "ann", "kind" => "profile" })
      expect(ProfileForm.last_saved).to include("username" => "ann", "password" => "secret", "tags" => %w[ruby])
      expect(HashStore.instance.keys).to be_empty
    end

    it "returns errors with 422" do
      api :post, "/api/profile/account", { username: "" }
      expect(last_response.status).to eq(422)
      expect(json["errors"]).to include("username" => ["can't be blank"])
      expect(json["error_messages"]).to include("Username can't be blank")
      expect(json["step"]).to eq("account")
    end

    it "refuses steps that aren't reachable yet with 409" do
      api :get, "/api/profile/interests"
      expect(last_response.status).to eq(409)
      expect(json).to include("error" => "step_not_reachable", "step" => "account")
    end

    it "returns 404 for unknown steps" do
      api :get, "/api/profile/nope"
      expect(last_response.status).to eq(404)
      expect(json).to include("error" => "unknown_step", "steps" => %w[account interests])
    end

    it "keeps each token's answers apart" do
      api :post, "/api/profile/account", { username: "ann", password: "secret" }
      ann = @token

      api :get, "/api/profile", token: nil
      expect(json["step"]).to eq("account")
      expect(@token).not_to eq(ann)

      api :get, "/api/profile", token: ann
      expect(json["step"]).to eq("interests")
    end

    it "accepts tokens made by the client, and saves nothing until an answer is posted" do
      uuid = SecureRandom.uuid
      api :get, "/api/profile", token: uuid
      expect(json["token"]).to eq(uuid)
      expect(HashStore.instance.keys).to be_empty

      api :post, "/api/profile/account", { username: "ann", password: "secret" }, token: uuid
      expect(HashStore.instance.keys).to eq(["api_profile_form:#{uuid}"])
    end

    it "ignores malformed tokens" do
      api :get, "/api/profile", token: "short"
      expect(json["token"]).not_to eq("short")
    end
  end

  context "with answers keyed by the signed-in user" do
    it "lets the user continue without a token, on any device" do
      header "X-User-Id", "7"
      api :post, "/api/user-profile/account", { username: "ann", password: "secret" }, token: nil
      expect(json["step"]).to eq("interests")

      header "X-User-Id", "7"
      api :get, "/api/user-profile", token: "some-other-device-token-123"
      expect(json["step"]).to eq("interests")

      header "X-User-Id", "8"
      api :get, "/api/user-profile", token: nil
      expect(json["step"]).to eq("account")
    end
  end

  context "with an HTML controller asked for JSON" do
    it "answers in JSON and keeps answers in the session" do
      api :post, "/survey/first", { survey_form: { name: "Ann" } }
      expect(last_response.status).to eq(200)
      expect(json).to include("step" => "second")
      expect(json).not_to have_key("token")

      api :get, "/survey"
      expect(json["step"]).to eq("second")
    end
  end
end
