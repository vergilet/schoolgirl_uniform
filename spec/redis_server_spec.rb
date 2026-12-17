# frozen_string_literal: true

require "spec_helper"

# Runs against a real Redis server when REDIS_URL is set (CI starts one).
RSpec.describe "Redis store against a real server", if: ENV["REDIS_URL"] do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  let(:redis) do
    require "redis"
    Redis.new(url: ENV.fetch("REDIS_URL"))
  end

  after { redis.keys("su_spec:*").each { |key| redis.del(key) } }

  it "keeps encrypted answers with an expiry, and deletes them at the end" do
    store = SchoolgirlUniform::Storage.build(:redis, { redis: redis, expires_in: 1.hour, namespace: "su_spec" }, session: {})
    store.write("form:token", { "name" => "Ann Smith" })

    raw_key = "su_spec:form:token"
    expect(redis.get(raw_key)).not_to include("Ann Smith")
    expect(redis.ttl(raw_key)).to be_between(3500, 3600)
    expect(store.read("form:token")).to eq("name" => "Ann Smith")

    store.delete("form:token")
    expect(redis.exists?(raw_key)).to be(false)
  end

  it "keeps answers without expiry when expires_in is nil" do
    store = SchoolgirlUniform::Storage.build(:redis, { redis: redis, expires_in: nil, namespace: "su_spec" }, session: {})
    store.write("form:token", { "name" => "Ann Smith" })

    expect(redis.ttl("su_spec:form:token")).to eq(-1)
    expect(store.read("form:token")).to eq("name" => "Ann Smith")
  end
end
