# frozen_string_literal: true

module SchoolgirlUniform
  # Turns a controller into a multistep form:
  #
  #   class CatgirlsSurveyController < ApplicationController
  #     include SchoolgirlUniform::Wizard
  #   end
  #
  # The step comes from the URL (/catgirls-survey/:step). A step can be opened
  # once every step before it is valid. Answers are kept in the session (or
  # the store chosen with wizard_storage) until the last step is saved.
  #
  # JSON requests (and ActionController::API controllers) get JSON instead of
  # views; see "API" in the README.
  module Wizard
    extend ActiveSupport::Concern

    TOKEN_HEADER = "X-Wizard-Token"
    TOKEN_FORMAT = /\A[A-Za-z0-9_-]{20,128}\z/

    included do
      class_attribute :wizard_storage_config, instance_accessor: false
      before_action :load_wizard_form, only: %i[show current]
      if respond_to?(:helper_method)
        helper_method :wizard_step_path, :wizard_previous_step_path, :wizard_param_key, :wizard_step_partial
      end
    end

    class_methods do
      # Where answers are kept between steps; see SchoolgirlUniform::Storage.
      # Defaults to SchoolgirlUniform.storage (the session).
      #
      #   wizard_storage :cache, expires_in: 2.hours
      #   wizard_storage :redis, redis: Redis.new
      #   wizard_storage :database
      #   wizard_storage MyStore.new
      def wizard_storage(type, **options)
        self.wizard_storage_config = [type, options]
      end

      private

      # Falls back to the gem's default views (show, _wizard, _form_errors).
      def local_prefixes
        super + ["schoolgirl_uniform/wizard"]
      end
    end

    # Resumes the form at the furthest step the user may open.
    def show
      return redirect_to(wizard_step_path(@form.furthest_step)) unless wizard_json?

      @form.step = @form.furthest_step
      render_wizard_json
    end

    def current
      requested_step = wizard_step_from_param
      return render_unknown_wizard_step if requested_step.nil? && wizard_json?
      return render_unreachable_wizard_step unless @form.step_reachable?(requested_step.to_s)

      @form.step = requested_step
      if request.post?
        submit_wizard_step
      else
        wizard_json? ? render_wizard_json : render(:show)
      end
    end

    private

    # The form class. Defaults to CatgirlsSurveyForm for CatgirlsSurveyController.
    def wizard_form_class
      "#{self.class.name.delete_suffix('Controller')}Form".constantize
    end

    # What the form's #save! passed to finish_with: records are loaded again
    # (nil if deleted since), hashes and arrays keep their shape (hashes take
    # string or symbol keys), and strings, numbers and booleans are as passed.
    # It comes from the session, so a user only ever sees their own result.
    #
    # nil when this user hasn't finished the wizard (or finished it with 3.2,
    # which kept only an id, of a model it can't tell). Raises ResultNotSet
    # when they have, but #save! didn't call finish_with (or passed nil, such
    # as a record that wasn't saved), so a forgotten line shows up at once.
    def finished_result
      return @finished_result if defined?(@finished_result)

      stored = session[wizard_result_session_key]
      @finished_result = stored && SchoolgirlUniform::Result.load(wizard_stored_result(stored))
    end

    # Deprecated: use finished_result, which gives records rather than ids.
    def finished_identifier
      SchoolgirlUniform.deprecator.warn(
        "finished_identifier is deprecated and will be removed in 4.0. Use finished_result, which returns " \
        "what save! passed to finish_with (records themselves, rather than their ids)."
      )
      stored = session[wizard_result_session_key]
      stored.nil? ? wizard_legacy_identifier : SchoolgirlUniform::Result.identifier(wizard_stored_result(stored))
    end

    def wizard_stored_result(stored)
      return stored["value"] if stored.key?("value")

      raise SchoolgirlUniform::ResultNotSet,
            "#{wizard_form_class.name}#save! didn't call finish_with, or passed it nil (e.g. a record that " \
            "wasn't saved), so there is no result to return. Call it in save!, e.g. finish_with user"
    end

    # A wizard finished with 3.2, before the upgrade, kept its identifier here.
    def wizard_legacy_identifier
      value = session[wizard_identifier_session_key]
      raise SchoolgirlUniform::ResultNotSet, "#{wizard_form_class.name}#save! set no identifier" if value == false

      value.is_a?(Hash) ? value.with_indifferent_access : value
    end

    # Step names appear in URLs with hyphens: contact_info is /contact-info.
    def wizard_step_path(step)
      url_for(action: :current, step: step.to_s.dasherize, only_path: true)
    end

    # Accepts both /contact-info and /contact_info.
    def wizard_step_from_param
      requested = params[:step].to_s.dasherize
      @form.steps.find { |step| step.dasherize == requested }
    end

    # nil on the first step.
    def wizard_previous_step_path
      index = @form.current_step_index
      wizard_step_path(@form.steps[index - 1]) if index&.positive?
    end

    def wizard_param_key
      "#{controller_name}_form"
    end

    # The partial for a step. Override to share step partials between wizards.
    def wizard_step_partial(step)
      "#{controller_path}/steps/#{step.underscore}"
    end

    # JSON for requests that ask for it, and always for ActionController::API.
    def wizard_json?
      request.format.json? || !is_a?(ActionController::Base)
    end

    def wizard_store
      @wizard_store ||= begin
        default_config = [SchoolgirlUniform.storage, SchoolgirlUniform.storage_options]
        type, options = self.class.wizard_storage_config || default_config
        store = SchoolgirlUniform::Storage.build(type, options, session: session)
        if wizard_session_store?(store) && session.respond_to?(:enabled?) && !session.enabled?
          raise ArgumentError, "#{self.class.name} has no session, so it cannot keep answers in it. " \
                               "Choose another store with wizard_storage (e.g. :cache)."
        end
        store
      end
    end

    def wizard_session_store?(store = wizard_store)
      store.is_a?(SchoolgirlUniform::Storage::Session)
    end

    # The session store keeps answers under the session key itself. Other
    # stores are keyed by a random token: kept in the session for HTML, and
    # sent by API clients in the X-Wizard-Token header.
    def wizard_storage_key
      return wizard_session_key if wizard_session_store?

      "#{wizard_param_key}:#{wizard_token}"
    end

    def wizard_token
      @wizard_token ||=
        if wizard_json?
          header_token = request.headers[TOKEN_HEADER].to_s
          header_token.match?(TOKEN_FORMAT) ? header_token : SecureRandom.urlsafe_base64(32)
        else
          session[wizard_token_session_key] ||= SecureRandom.urlsafe_base64(24)
        end
    end

    def load_wizard_form
      @form = wizard_form_class.new(stored_wizard_attributes)
    end

    def submit_wizard_step
      submitted = submitted_wizard_params
      @form.assign_attributes(submitted)
      # Each submitted field replaces its stored value as a whole, so keys removed
      # from a hash field are gone (deep_merge would keep them).
      @stored_wizard_data = stored_wizard_data.merge(submitted)
      wizard_store.write(wizard_storage_key, @stored_wizard_data)

      return render_invalid_wizard_step unless @form.valid?
      return advance_wizard unless @form.last_step?

      # Every step is validated again before saving: answers to earlier steps
      # may have been changed since, so their validations must still hold.
      return render_invalid_wizard_step unless @form.all_steps_valid? && @form.save_form!

      result = @form.finished_with
      finish_wizard(result)
      return render(json: wizard_json_finished(result), status: :created) if wizard_json?

      redirect_to wizard_finish_url_options, status: :see_other
    end

    def advance_wizard
      next_step = @form.steps[@form.current_step_index + 1]
      return redirect_to(wizard_step_path(next_step), status: :see_other) unless wizard_json?

      @form.step = next_step
      render_wizard_json
    end

    # 422 is required for Turbo to display a re-rendered form.
    def render_invalid_wizard_step
      wizard_json? ? render_wizard_json(status: 422) : render(:show, status: 422)
    end

    def render_unreachable_wizard_step
      furthest_step = @form.furthest_step
      return redirect_to(wizard_step_path(furthest_step), status: :see_other) unless wizard_json?

      @form.step = furthest_step
      render_wizard_json(status: :conflict, error: "step_not_reachable")
    end

    def render_unknown_wizard_step
      render json: { error: "unknown_step", steps: @form.steps }, status: :not_found
    end

    def render_wizard_json(status: :ok, error: nil)
      state = wizard_json_state
      state = state.except(:token) if state[:token].nil?
      state[:error] = error if error
      render json: state, status: status
    end

    # The state an API client needs to render the current step. Sensitive
    # attributes are left out. Override to add your own fields.
    def wizard_json_state
      index = @form.current_step_index

      {
        token: (wizard_token unless wizard_session_store?),
        step: @form.current_step,
        steps: wizard_json_steps,
        previous_step: (@form.steps[index - 1] if index.positive?),
        next_step: @form.steps[index + 1],
        fields: @form.class.attributes_for_step(@form.current_step),
        attributes: @form.attributes.except("step", *@form.class.sensitive_attribute_names),
        errors: @form.errors.to_hash,
        error_messages: @form.errors.full_messages
      }
    end

    # Every step, with what a client needs to show a step indicator.
    def wizard_json_steps
      furthest_index = @form.steps.index(@form.furthest_step)

      @form.steps.each_with_index.map do |step, step_index|
        { name: step, title: @form.step_title(step), description: @form.step_description(step),
          path: wizard_step_path(step), reachable: step_index <= furthest_index }
      end
    end

    def finish_wizard(result)
      wizard_store.delete(wizard_storage_key)
      return if wizard_json?

      session.delete(wizard_token_session_key)
      session.delete(wizard_identifier_session_key)
      dumped = SchoolgirlUniform::Result.dump(result)
      # Sessions drop nil values, so finishing without a result is kept as {}.
      session[wizard_result_session_key] = dumped.nil? ? {} : { "value" => dumped }
    end

    # What API clients get once the last step is saved: the result, with
    # records as their ids. `identifier` (as in 3.2) is deprecated.
    def wizard_json_finished(result)
      { finished: true,
        result: SchoolgirlUniform::Result.for_json(result),
        identifier: SchoolgirlUniform::Result.identifier(SchoolgirlUniform::Result.dump(result)) }
    end

    def wizard_finish_url_options
      { action: :finish }
    end

    # Read once per request.
    def stored_wizard_data
      @stored_wizard_data ||= begin
        data = wizard_store.read(wizard_storage_key)
        data.is_a?(Hash) ? data.stringify_keys : {}
      end
    end

    def stored_wizard_attributes
      stored_wizard_data.slice(*(wizard_form_class.attribute_names - ["step"]))
    end

    # Only the current step's attributes are accepted. Arrays and hashes of
    # scalars are allowed for attributes that receive them. Blank values of
    # sensitive attributes keep the stored value. A `step` param is ignored:
    # the URL decides the step.
    def submitted_wizard_params
      form_params = params[wizard_param_key]
      form_params = params if form_params.nil? && wizard_json?
      return {} unless form_params.is_a?(ActionController::Parameters)

      names = wizard_form_class.attributes_for_step(@form.current_step)
      permitted = form_params.slice(*names).permit(*wizard_permit_list(form_params, names)).to_hash
      sensitive = wizard_form_class.sensitive_attribute_names
      permitted.reject { |name, value| sensitive.include?(name) && value.blank? }
    end

    def wizard_permit_list(form_params, names)
      names.map do |name|
        case form_params[name]
        when Array then { name => [] }
        when ActionController::Parameters then { name => {} }
        else name
        end
      end
    end

    def wizard_session_key
      wizard_param_key
    end

    def wizard_result_session_key
      "#{wizard_session_key}_result"
    end

    # Where 3.2 kept the identifier.
    def wizard_identifier_session_key
      "#{wizard_session_key}_identifier"
    end

    def wizard_token_session_key
      "#{wizard_session_key}_token"
    end
  end
end
