# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Per-step form DSL" do
  it "declares steps in order with titles and predicates" do
    form = ProfileForm.new
    expect(form.steps).to eq(%w[account interests])
    expect(form.step_title("account")).to eq("Account")
    expect(form).to be_account
    expect(form).not_to be_interests
  end

  it "lists the steps on the class" do
    expect(ProfileForm.steps).to eq(%w[account interests])
    expect(SurveyForm.steps).to eq(%w[first second contact_info])
  end

  it "knows which attributes belong to each step" do
    expect(ProfileForm.attributes_for_step("account")).to eq(%w[username password])
    expect(ProfileForm.attributes_for_step(:interests)).to eq(%w[tags settings])
    expect(ProfileForm.attributes_for_step("unknown")).to eq([])
  end

  it "accepts every attribute on every step for forms declared with `steps`" do
    expect(SurveyForm.attributes_for_step("first")).to eq(%w[name age email])
  end

  it "runs a step's validations only on that step, combined with their own conditions" do
    klass = Class.new do
      include SchoolgirlUniform::Uniformable
      def self.name
        "ConditionalForm"
      end

      attr_accessor :strict

      step :one do
        attribute :code, :string
        validates :code, presence: true, if: :strict
      end
      step :two
    end

    expect(klass.new(step: "one")).to be_valid
    expect(klass.new(step: "one", strict: true)).not_to be_valid
    expect(klass.new(step: "two", strict: true)).to be_valid
  end

  it "marks sensitive attributes" do
    expect(ProfileForm.sensitive_attribute_names).to eq(%w[password])
  end
end
