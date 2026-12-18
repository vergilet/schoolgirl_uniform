class SurveyController < ApplicationController
  include SchoolgirlUniform::Wizard

  def finish
    @record = finished_result
    redirect_to action: :show unless @record
  end
end
