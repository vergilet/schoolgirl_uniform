# frozen_string_literal: true

require "spec_helper"
require "rake"

RSpec.describe "SchoolgirlUniform.purge_expired_drafts" do
  let(:drafts) { SchoolgirlUniform::Storage::Database::Draft }

  def draft(key, age)
    drafts.create!(key: key, data: "x", updated_at: age.ago)
  end

  after do
    SchoolgirlUniform.storage = nil
    SchoolgirlUniform.storage_options = nil
  end

  it "uses the longest lifetime the wizards are configured with" do
    # DatabaseSurveyController: wizard_storage :database, expires_in: 1.hour
    draft("fresh", 30.minutes)
    draft("old", 2.hours)

    expect(SchoolgirlUniform.purge_expired_drafts).to eq(1)
    expect(drafts.pluck(:key)).to eq(["fresh"])
  end

  it "keeps drafts a longer global lifetime still reads" do
    SchoolgirlUniform.storage = :database
    SchoolgirlUniform.storage_options = { expires_in: 7.days }
    draft("two_hours", 2.hours)
    draft("eight_days", 8.days)

    expect(SchoolgirlUniform.purge_expired_drafts).to eq(1)
    expect(drafts.pluck(:key)).to eq(["two_hours"])
  end

  it "deletes nothing when a wizard's drafts never expire" do
    allow(DatabaseSurveyController).to receive(:wizard_storage_config).and_return([:database, { expires_in: nil }])
    draft("ancient", 1.year)

    expect(SchoolgirlUniform.purge_expired_drafts).to eq(0)
    expect(drafts.count).to eq(1)
  end

  it "takes older_than: when given" do
    draft("ten_minutes", 10.minutes)
    draft("thirty_minutes", 30.minutes)

    expect(SchoolgirlUniform.purge_expired_drafts(older_than: 20.minutes)).to eq(1)
    expect(drafts.pluck(:key)).to eq(["ten_minutes"])
  end

  it "runs as bin/rails schoolgirl_uniform:purge_drafts" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("schoolgirl_uniform:purge_drafts")
    draft("old", 2.hours)

    expect { Rake::Task["schoolgirl_uniform:purge_drafts"].execute }
      .to output("Deleted 1 expired schoolgirl_uniform draft.\n").to_stdout
    expect(drafts.count).to eq(0)
  end
end
