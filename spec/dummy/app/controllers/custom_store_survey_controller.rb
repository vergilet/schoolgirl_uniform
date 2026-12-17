class CustomStoreSurveyController < SurveyController
  wizard_storage HashStore.instance

  private

  def wizard_form_class = SurveyForm
  def wizard_step_partial(step) = "survey/steps/#{step}"
end
