# frozen_string_literal: true

require "spec_helper"

RSpec.describe SchoolgirlUniform::Result do
  # What a cookie session does to a value between two requests.
  def through_session(value)
    JSON.parse(JSON.generate("v" => described_class.dump(value)))["v"]
  end

  def round_trip(value)
    described_class.load(through_session(value))
  end

  let(:user) { User.create!(name: "Ann", email: "ann@example.com") }

  it "gives a record back as the record" do
    expect(round_trip(user)).to eq(user)
  end

  it "keeps strings, numbers and booleans as they were" do
    expect(round_trip("42")).to eq("42")
    expect(round_trip(42)).to eq(42)
    expect(round_trip(1.5)).to eq(1.5)
    expect(round_trip(false)).to be(false)
  end

  it "keeps a hash's shape, with records in it loaded, and string or symbol keys" do
    result = round_trip(user: user, users: [user], plan: 3, nested: { note: "x" }, none: nil)
    expect(result[:user]).to eq(user)
    expect(result["users"]).to eq([user])
    expect(result[:plan]).to eq(3)
    expect(result[:nested][:note]).to eq("x")
    expect(result).to have_key(:none)
  end

  it "keeps other values as their JSON value" do
    expect(round_trip(Date.new(2000, 1, 2))).to eq("2000-01-02")
    expect(round_trip(:done)).to eq("done")
  end

  it "has nothing to keep for nil or a record that isn't saved" do
    expect(described_class.dump(nil)).to be_nil
    expect(described_class.dump(User.new)).to be_nil
  end

  it "keeps the session small: a record is its GlobalID" do
    expect(JSON.generate(described_class.dump(user)).bytesize).to be < 80
  end
end
