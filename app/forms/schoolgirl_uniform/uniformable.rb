# frozen_string_literal: true

module SchoolgirlUniform
  module Uniformable
    extend ActiveSupport::Concern

    # Included before this module's class methods, so its `attribute` and
    # `validate` below run first and can scope them to a step.
    include ActiveModel::Model
    include ActiveModel::Attributes

    included do
      class_attribute :_step_details, instance_accessor: false, default: {}
      class_attribute :_step_attributes, instance_accessor: false, default: {}
      class_attribute :_sensitive_attributes, instance_accessor: false, default: []
      class_attribute :_step_predicates, instance_accessor: false, default: []
    end

    class_methods do
      # Declares all steps at once; validations use `if: :first?` and so on.
      # Without arguments, returns the step names.
      def steps(*step_list)
        return defined_steps if step_list.empty?

        list = step_list.flatten.map(&:to_s)
        raise ArgumentError, "#{name}.steps needs at least one step" if list.empty?

        @defined_steps = []
        list.each { |step_name| register_step(step_name) }
      end

      # Declares one step with its own attributes and validations:
      #
      #   step :credentials, title: "Credentials", description: "How you sign in" do
      #     attribute :username, :string
      #     validates :username, presence: true
      #   end
      #
      # Only the attributes declared in a step are accepted when it is submitted.
      # title: and description: are the texts used when no translation exists
      # (see step_title).
      #
      # The block runs in the form class, so anything a form can contain works
      # in it: methods, with_options, and every validation macro. Attributes and
      # validations declared in it belong to the step.
      def step(step_name, title: nil, description: nil, &block)
        step_name = step_name.to_s
        register_step(step_name)
        details = { title: title, description: description }.compact
        self._step_details = _step_details.merge(step_name => details) if details.any?
        return unless block

        outer_step = @declaring_step
        @declaring_step = step_name
        class_exec(&block)
      ensure
        @declaring_step = outer_step if block
      end

      # Inside a `step` block, the attribute belongs to that step.
      def attribute(name, *args, **options)
        super.tap do
          if @declaring_step
            declared = _step_attributes
            self._step_attributes = declared.merge(@declaring_step => [*declared[@declaring_step], name.to_s].uniq)
          end
        end
      end

      # Every validation macro (validates, validates_with, validates_*_of,
      # validate) ends here. Inside a `step` block, it only runs on that step,
      # in addition to its own if: conditions.
      def validate(*args, &block)
        return super unless @declaring_step

        options = args.extract_options!
        options[:if] = [:"#{@declaring_step}?", *Array(options[:if])]
        super(*args, options, &block)
      end

      # Attributes that keep their stored value when resubmitted blank (e.g.
      # passwords: password fields render empty) and are left out of JSON
      # responses. Render them with password_field, which never shows them.
      def sensitive(*names)
        self._sensitive_attributes = (_sensitive_attributes + names.map(&:to_s)).uniq
      end

      def sensitive_attribute_names
        _sensitive_attributes
      end

      def defined_steps
        return @defined_steps if defined?(@defined_steps) && @defined_steps

        superclass.respond_to?(:defined_steps) ? superclass.defined_steps : []
      end

      # A step's title, in the current locale:
      #
      #   1. the translation at schoolgirl_uniform.steps.<form>.<step>.title,
      #      e.g. schoolgirl_uniform.steps.catgirls_survey_form.contact_info.title
      #      (or under a parent form's key, for subclasses)
      #   2. the title: given to `step`
      #   3. the step name, humanized ("Contact info")
      def step_title(step_name)
        translate_step(step_name, :title) || step_name.to_s.humanize
      end

      # Like step_title, from ...<step>.description or the description: given
      # to `step`. nil when there is none.
      def step_description(step_name)
        translate_step(step_name, :description)
      end

      # The attributes a step accepts: those declared in its `step` block, or
      # every attribute when the form declares its steps with `steps`.
      def attributes_for_step(step_name)
        return _step_attributes.fetch(step_name.to_s, []) if _step_attributes.any?

        attribute_names - ["step"]
      end

      # steps_details (1.x and 2.0) was removed in 3.0. Fail at boot with
      # directions instead of silently ignoring it.
      def singleton_method_added(method_name)
        super
        return unless method_name == :steps_details

        raise NotImplementedError,
              "#{name}.steps_details was removed in schoolgirl_uniform 3.0. Give each step its texts with " \
              "`step :name, title: \"...\", description: \"...\"`, or translate them under " \
              "schoolgirl_uniform.steps.#{name ? model_name.i18n_key : '<form>'}.<step>.title and .description. " \
              "See \"Upgrading to 3.0\" in the README."
      end

      private

      def translate_step(step_name, key)
        default = _step_details.dig(step_name.to_s, key).to_s
        keys = step_translation_scopes.map { |scope| :"#{scope}.#{step_name}.#{key}" }
        return default.presence if keys.empty?

        I18n.t(keys.first, default: [*keys.drop(1), default]).presence
      end

      # This form's key and its parent forms' keys, nearest first.
      def step_translation_scopes
        ancestors.select { |klass| klass.is_a?(Class) && klass.name && klass.include?(SchoolgirlUniform::Uniformable) }
                 .map { |klass| "schoolgirl_uniform.steps.#{klass.model_name.i18n_key}" }
      end

      def register_step(step_name)
        predicate = :"#{step_name}?"
        unless _step_predicates.include?(predicate)
          if method_defined?(predicate) || private_method_defined?(predicate)
            raise ArgumentError, "#{name || 'This form'} can't have a step named #{step_name.inspect}: " \
                                 "its check, #{predicate}, is already a method. Choose another name."
          end

          define_method(predicate) { current_step == step_name }
          self._step_predicates = [*_step_predicates, predicate]
        end

        @defined_steps = [*defined_steps, step_name].uniq.freeze
        attribute :step, :string, default: @defined_steps.first
      end
    end

    # Call in #save! with what the finish page needs. The controller gets it
    # back with finished_result, records loaded again:
    #
    #   finish_with user
    #   finish_with user: user, plan: plan
    def finish_with(result)
      @finished_with = result
    end

    # What #save! passed to finish_with. Falls back, deprecated, to an
    # identifier set as in 3.2 (self.identifier = or @identifier =).
    def finished_with
      return @finished_with if defined?(@finished_with)
      return unless instance_variable_defined?(:@identifier)

      SchoolgirlUniform.deprecator.warn(
        "Setting identifier in #{self.class.name}#save! is deprecated and will be removed in 4.0. " \
        "Call finish_with instead (e.g. finish_with user), and read it in the controller with finished_result."
      )
      @identifier
    end

    # Deprecated: call finish_with in #save!.
    attr_accessor :identifier

    def save!
      raise NotImplementedError, "#{self.class.name} must implement #save!"
    end

    # Runs #save! in a transaction. Validation failures of saved records are
    # copied onto the form and roll the transaction back; so does adding errors
    # to the form inside #save!. Any other exception propagates (after rollback),
    # so bugs reach your error tracker instead of being shown to the user.
    #
    # On failure the form moves to the first step that has a field with an
    # error (see #first_step_with_errors), so the user can correct it there.
    def save_form!
      if active_record?
        ActiveRecord::Base.transaction do
          save_collecting_errors!
          raise ActiveRecord::Rollback if errors.any?
        end
      else
        save_collecting_errors! # Without Active Record, #save! saves however it likes.
      end
      return true if errors.empty?

      self.step = first_step_with_errors || current_step
      false
    end

    # The first step whose own fields have errors. Errors of associated records
    # (contact_info.email) count for the field of the same name (email). nil
    # when no step declares its fields (forms using `steps %w[...]`) or the
    # errors are on fields no step has, such as :base.
    def first_step_with_errors
      return if self.class._step_attributes.empty?

      error_fields = errors.attribute_names.map { |name| name.to_s.split(".").last }
      steps.find { |step_name| self.class.attributes_for_step(step_name).intersect?(error_fields) }
    end

    # Validates every step in order. On failure the form is moved to the first
    # invalid step, with that step's errors, and false is returned.
    def all_steps_valid?
      invalid_step = first_invalid_step
      return true unless invalid_step

      self.step = invalid_step
      valid? # fills in that step's errors
      false
    end

    # The furthest step a user may open: the first step that is not valid yet,
    # or the last step when every step is valid. Leaves the form as it is.
    def furthest_step
      first_invalid_step || steps.last
    end

    # A step can be opened once every step before it is valid.
    def step_reachable?(step_name)
      index = steps.index(step_name.to_s)
      !index.nil? && index <= steps.index(furthest_step)
    end

    def current_step
      steps.include?(step) ? step : steps.first
    end

    # Deprecated: moves the form to the next step if the current one is valid.
    # Use steps[current_step_index + 1] for the next step's name.
    def next_step
      SchoolgirlUniform.deprecator.warn("#{self.class.name}#next_step is deprecated and will be removed in 4.0. " \
                                        "Use form.steps[form.current_step_index + 1] for the next step's name.")
      return if last_step? || !valid?

      shift_step(1)
    end

    # Deprecated: moves the form to the previous step.
    # Use steps[current_step_index - 1] for the previous step's name.
    def previous_step
      SchoolgirlUniform.deprecator.warn("#{self.class.name}#previous_step is deprecated and will be removed in 4.0. " \
                                        "Use form.steps[form.current_step_index - 1] for the previous step's name.")
      return if first_step?

      shift_step(-1)
    end

    def first_step?
      current_step == steps.first
    end

    def last_step?
      current_step == steps.last
    end

    def steps
      self.class.defined_steps
    end

    def step_title(step_name)
      self.class.step_title(step_name)
    end

    def step_description(step_name)
      self.class.step_description(step_name)
    end

    def current_step_index
      steps.index(current_step)
    end

    def persisted?
      false
    end

    private

    # Each step is checked on a copy, so the form's step and errors stay as
    # they are (ActiveModel gives a dup its own attributes and errors).
    def first_invalid_step
      steps.find do |step_name|
        probe = dup
        probe.step = step_name
        probe.invalid?
      end
    end

    def shift_step(delta)
      idx = current_step_index
      return unless idx

      new_index = idx + delta
      self.step = steps[new_index] if new_index >= 0 && new_index < steps.length
    end

    def save_collecting_errors!
      save!
    rescue ActiveModel::ValidationError => e
      merge_errors_from(e.model, e.message)
    rescue *record_save_errors => e
      merge_errors_from(e.record, e.message)
    end

    def active_record?
      defined?(ActiveRecord::Base) ? true : false
    end

    # Errors of records saved with save!/create!. Empty without Active Record,
    # which rescues nothing.
    def record_save_errors
      active_record? ? [ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved] : []
    end

    def merge_errors_from(record, fallback_message)
      # The form itself (e.g. save! called validate!): its errors are already here.
      if record.equal?(self)
        errors.add(:base, fallback_message) if errors.empty?
        return
      end

      count_before = errors.size
      # import keeps each error's type (:taken) and options, not just its message.
      record&.errors&.each { |error| errors.import(error) }
      errors.add(:base, fallback_message) if errors.size == count_before
    end
  end
end
