class SignupController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    render plain: "Signed up #{User.find(finished_identifier).email}"
  end
end
