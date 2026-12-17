class SurveyController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    @record = User.find_by(id: finished_identifier)
    redirect_to action: :show unless @record
  end
end
