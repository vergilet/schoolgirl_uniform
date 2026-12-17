# frozen_string_literal: true

require "spec_helper"

RSpec.describe SchoolgirlUniform do
  it "has a version number" do
    expect(SchoolgirlUniform::VERSION).to match(/\A\d+\.\d+\.\d+/)
  end

  it "eager loads cleanly, as production does" do
    expect { Zeitwerk::Loader.eager_load_all }.not_to raise_error
    expect(SchoolgirlUniform::BaseController).to be < ActionController::Base
    expect(SchoolgirlUniform::Wizard).to be_a(Module)
    expect(SchoolgirlUniform::Carrier).to be_a(Class)
    expect(SchoolgirlUniform::Uniformable).to be_a(Module)
  end

  it "registers its deprecator with the app" do
    expect(Rails.application.deprecators[:schoolgirl_uniform]).to be(SchoolgirlUniform.deprecator)
  end

  it "protects the wizard against CSRF regardless of the host app's settings" do
    expect(SchoolgirlUniform::BaseController.forgery_protection_strategy)
      .to eq(ActionController::RequestForgeryProtection::ProtectionMethods::Exception)
  end
end
