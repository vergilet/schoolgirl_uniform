# frozen_string_literal: true

module SchoolgirlUniform
  # Turns a controller into a multistep form:
  #
  #   class CatgirlsSurveyController < ApplicationController
  #     include SchoolgirlUniform::Wizard
  #   end
  #
  # The step comes from the URL (/catgirls_survey/:step). A step can be opened
  # once every step before it is valid; answers are kept in the session until
  # the last step is submitted and the form is saved.
  module Wizard
    extend ActiveSupport::Concern

    included do
      before_action :load_wizard_form
      helper_method :wizard_step_path, :wizard_previous_step_path, :wizard_param_key
    end

    class_methods do
      private

      # Falls back to the gem's default views (show, _wizard, _form_errors).
      def local_prefixes
        super + ["schoolgirl_uniform/wizard"]
      end
    end

    # Resumes the form at the furthest step the user may open.
    def show
      redirect_to wizard_step_path(@form.furthest_step)
    end

    def current
      requested_step = params[:step].to_s
      unless @form.step_reachable?(requested_step)
        return redirect_to(wizard_step_path(@form.furthest_step), status: :see_other)
      end

      @form.step = requested_step
      request.post? ? submit_wizard_step : render(:show)
    end

    private

    # The form class. Defaults to CatgirlsSurveyForm for CatgirlsSurveyController.
    def wizard_form_class
      "#{self.class.name.delete_suffix('Controller')}Form".constantize
    end

    # The value set as `identifier` in the form's #save!, as a param string.
    # It comes from the session, so a user only ever sees their own result.
    def finished_identifier
      session[wizard_identifier_session_key]
    end

    def wizard_step_path(step)
      url_for(action: :current, step: step, only_path: true)
    end

    # nil on the first step.
    def wizard_previous_step_path
      index = @form.current_step_index
      wizard_step_path(@form.steps[index - 1]) if index&.positive?
    end

    def wizard_param_key
      "#{controller_name}_form"
    end

    def load_wizard_form
      @form = wizard_form_class.new(stored_wizard_attributes)
    end

    def submit_wizard_step
      submitted = submitted_wizard_params
      @form.assign_attributes(submitted)
      session[wizard_session_key] = stored_wizard_data.deep_merge(submitted)

      return render_invalid_wizard_step unless @form.valid?
      return redirect_to(wizard_step_path(@form.steps[@form.current_step_index + 1]), status: :see_other) unless @form.last_step?

      # Every step is validated again before saving: answers to earlier steps
      # can be resubmitted from any step, so their validations must still hold.
      return render_invalid_wizard_step unless @form.all_steps_valid? && @form.save_form!

      finish_wizard
      redirect_to wizard_finish_url_options, status: :see_other
    end

    # 422 is required for Turbo to display a re-rendered form.
    def render_invalid_wizard_step
      render :show, status: 422
    end

    def finish_wizard
      session.delete(wizard_session_key)
      session[wizard_identifier_session_key] = @form.identifier.to_param
    end

    def wizard_finish_url_options
      { action: :finish }
    end

    def stored_wizard_data
      session[wizard_session_key].presence || {}
    end

    def stored_wizard_attributes
      stored_wizard_data.slice(*permitted_wizard_attributes)
    end

    # `step` is accepted (1.x views post it) but ignored: the URL decides the step.
    def submitted_wizard_params
      form_params = params[wizard_param_key]
      return {} unless form_params.is_a?(ActionController::Parameters)

      form_params.permit(*permitted_wizard_attributes, :step).except(:step).to_hash
    end

    def permitted_wizard_attributes
      wizard_form_class.attribute_names - ["step"]
    end

    def wizard_session_key
      wizard_param_key
    end

    def wizard_identifier_session_key
      "#{wizard_session_key}_identifier"
    end
  end
end
