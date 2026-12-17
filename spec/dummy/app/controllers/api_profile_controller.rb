class ApiProfileController < ActionController::API
  include SchoolgirlUniform::Wizard
  wizard_storage HashStore.instance

  private

  def wizard_form_class
    ProfileForm
  end
end
