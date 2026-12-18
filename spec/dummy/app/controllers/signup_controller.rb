class SignupController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    render plain: "Signed up #{finished_result.email}"
  end
end
