# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Errors raised while saving" do
  include Rack::Test::Methods

  def app
    Rails.application
  end

  def submit(step, attrs)
    post("/signup/#{step}", signup_form: attrs)
  end

  before { User.create!(email: "taken@example.com") }

  it "shows a record's error on the step with that field, and saves once it is fixed" do
    submit(:account, email: "taken@example.com")
    submit(:details, age: 30)

    expect(last_response.status).to eq(422)
    expect(last_response.body).to include('action="/signup/account"', 'name="signup_form[email]"',
                                          "Email has already been taken")
    expect(last_response.body).not_to include('name="signup_form[age]"')

    submit(:account, email: "new@example.com")
    expect(URI(last_response.location).path).to eq("/signup/details")
    submit(:details, age: 30)
    follow_redirect!
    expect(last_response.body).to eq("Signed up new@example.com")
  end

  it "points API clients to that step too" do
    header "Accept", "application/json"
    submit(:account, email: "taken@example.com")
    submit(:details, age: 30)

    json = JSON.parse(last_response.body)
    expect(last_response.status).to eq(422)
    expect(json).to include("step" => "account", "fields" => ["email"],
                            "errors" => { "email" => ["has already been taken"] })
  end

  it "keeps the type of a record's errors on the form" do
    form = SignupForm.new(email: "taken@example.com", age: 30)
    expect(form.save_form!).to be(false)
    expect(form.errors.of_kind?(:email, :taken)).to be(true)
  end
end

RSpec.describe SchoolgirlUniform::Uniformable, "#first_step_with_errors" do
  it "matches errors of associated records by their field name" do
    form = SignupForm.new
    form.errors.add(:"user.email", "is invalid")
    expect(form.first_step_with_errors).to eq("account")
  end

  it "is nil for errors on no step's field, and for forms declared with `steps`" do
    form = SignupForm.new
    form.errors.add(:base, "Something went wrong")
    expect(form.first_step_with_errors).to be_nil

    survey = SurveyForm.new
    survey.errors.add(:name, "is taken")
    expect(survey.first_step_with_errors).to be_nil
  end
end

RSpec.describe SchoolgirlUniform::Uniformable, "#save_form! errors" do
  it "calls save! and collects ActiveModel validation errors" do
    form_class = Class.new do
      include SchoolgirlUniform::Uniformable
      step(:only) { attribute :name, :string }

      def save!
        raise ActiveModel::ValidationError, self if name == "bad"

        finish_with "ok"
      end
    end

    good = form_class.new(name: "good")
    allow(good).to receive(:active_record?).and_return(false)
    expect(ActiveRecord::Base).not_to receive(:transaction)
    expect(good.save_form!).to be(true)
    expect(good.finished_with).to eq("ok")

    bad = form_class.new(name: "bad")
    allow(bad).to receive(:active_record?).and_return(false)
    expect(bad.save_form!).to be(false)
    expect(bad.errors[:base]).to be_present
  end

  it "keeps the form's own errors when save! raises a ValidationError for the form" do
    form_class = Class.new do
      include SchoolgirlUniform::Uniformable
      step(:only) { attribute :name, :string }

      def self.name
        "ReservedNameForm"
      end

      def save!
        errors.add(:name, "is reserved")
        raise ActiveModel::ValidationError, self
      end
    end

    form = form_class.new(name: "admin")
    expect(Timeout.timeout(2) { form.save_form! }).to be(false)
    expect(form.errors.full_messages).to eq(["Name is reserved"])
  end
end
