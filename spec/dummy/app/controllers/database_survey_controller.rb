class DatabaseSurveyController < SurveyController
  wizard_storage :database, expires_in: 1.hour

  private

  def wizard_form_class
    SurveyForm
  end

  def wizard_step_partial(step)
    "survey/steps/#{step}"
  end
end
