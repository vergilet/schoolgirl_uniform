# frozen_string_literal: true

require "spec_helper"

# A controller and views as schoolgirl_uniform 1.x generated them.
SchoolgirlUniform.deprecator.silence do
  class LegacySurveyController < SchoolgirlUniform::BaseController
    def initialize_form
      @form = LegacySurveyForm.new(session[session_key] || {})
    end

    def finish
      @record = User.find_by(id: params[:identifier])
    end

    def paths
      {
        current: current_legacy_survey_path(step: @form.current_step),
        previous: previous_legacy_survey_path
      }
    end
  end
end

RSpec.describe "1.x controllers (SchoolgirlUniform::BaseController)" do
  include Rack::Test::Methods

  def app = Rails.application

  def submit(step, attrs)
    post "/legacy_survey/current?step=#{step}", legacy_survey_form: attrs.merge(step: step)
  end

  def redirected_to
    URI(last_response.location).request_uri
  end

  it "keeps working with the old routes and views" do
    get "/legacy_survey"
    expect(redirected_to).to eq("/legacy_survey/current?step=first")

    submit(:first, name: "Ann")
    expect(redirected_to).to eq("/legacy_survey/current?step=second")

    follow_redirect!
    expect(last_response.status).to eq(200)
    expect(last_response.body).to include('href="/legacy_survey/current?step=first">Back')
    expect(last_response.body).not_to include('data-layout="application"')

    submit(:second, age: 20)
    submit(:contact_info, email: "ann@example.com")
    expect(redirected_to).to eq("/legacy_survey/finish?identifier=#{User.last.id}")

    follow_redirect!
    expect(last_response.body).to include("Legacy finished: Ann")
  end

  it "redirects the old previous route to the current step" do
    submit(:first, name: "Ann")
    get "/legacy_survey/previous"
    expect(redirected_to).to eq("/legacy_survey")
  end

  it "warns that initialize_form and paths overrides are no longer used" do
    expect(SchoolgirlUniform.deprecator).to receive(:warn).with(/#paths is no longer called/)
    expect(SchoolgirlUniform.deprecator).to receive(:warn).with(/#initialize_form is no longer called/)

    Class.new(SchoolgirlUniform::BaseController) do
      def paths = {}
      def initialize_form; end
    end
  end
end
