# frozen_string_literal: true

module SchoolgirlUniform
  module Uniformable
    extend ActiveSupport::Concern

    included do
      include ActiveModel::Model
      include ActiveModel::Attributes

      class_attribute :_step_details, instance_accessor: false, default: {}
      class_attribute :_step_attributes, instance_accessor: false, default: {}
      class_attribute :_sensitive_attributes, instance_accessor: false, default: []
    end

    # Evaluates a `step` block: attributes declared in it belong to the step,
    # and its validations only run on that step.
    class StepBuilder
      def initialize(form_class, step_name)
        @form_class = form_class
        @step_name = step_name
      end

      def attribute(name, *args, **options)
        @form_class.attribute(name, *args, **options)
        declared = @form_class._step_attributes
        @form_class._step_attributes = declared.merge(@step_name => [*declared[@step_name], name.to_s].uniq)
      end

      def validates(*args, **options)
        @form_class.validates(*args, **on_this_step(options))
      end

      def validate(*args, **options, &block)
        @form_class.validate(*args, **on_this_step(options), &block)
      end

      def sensitive(*names)
        @form_class.sensitive(*names)
      end

      private

      def on_this_step(options)
        options.merge(if: [:"#{@step_name}?", *Array(options[:if])])
      end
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
      def step(step_name, title: nil, description: nil, &block)
        step_name = step_name.to_s
        register_step(step_name)
        details = { title: title, description: description }.compact
        self._step_details = _step_details.merge(step_name => details) if details.any?
        StepBuilder.new(self, step_name).instance_eval(&block) if block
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

      # { step: "Title" } or { step: { title: "Title", description: "..." } }.
      # Defined by `step ... title:, description:`, or override this method.
      def steps_details
        defined_steps.to_h { |step| [step.to_sym, _step_details[step] || step] }
      end

      # The attributes a step accepts: those declared in its `step` block, or
      # every attribute when the form declares its steps with `steps`.
      def attributes_for_step(step_name)
        return _step_attributes.fetch(step_name.to_s, []) if _step_attributes.any?

        attribute_names - ["step"]
      end

      private

      def register_step(step_name)
        @defined_steps = [*defined_steps, step_name].uniq.freeze
        attribute :step, :string, default: @defined_steps.first

        helper_method_name = "#{step_name}?"
        define_method(helper_method_name) { current_step == step_name } unless method_defined?(helper_method_name)
      end
    end

    # Set this inside #save! to pass a result (e.g. a record id) to the finish page.
    attr_reader :identifier

    def save!
      raise NotImplementedError, "#{self.class.name} must implement #save!"
    end

    # Runs #save! in a transaction. Validation failures of saved records are
    # copied onto the form and roll the transaction back; so does adding errors
    # to the form inside #save!. Any other exception propagates (after rollback),
    # so bugs reach your error tracker instead of being shown to the user.
    def save_form!
      raise "ActiveRecord is required to save a SchoolgirlUniform form" unless defined?(ActiveRecord::Base)

      ActiveRecord::Base.transaction do
        save!
        raise ActiveRecord::Rollback if errors.any?
      rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved => e
        merge_errors_from(e.record, e.message)
        raise ActiveRecord::Rollback
      rescue ActiveModel::ValidationError => e
        merge_errors_from(e.model, e.message)
        raise ActiveRecord::Rollback
      end
      errors.empty?
    end

    # Validates every step in order. On failure the form is moved to the first
    # invalid step (with its errors) and false is returned.
    def all_steps_valid?
      original_step = current_step
      steps.each do |step_name|
        self.step = step_name
        return false unless valid?
      end
      self.step = original_step
      true
    end

    # The furthest step a user may open: the first step that is not valid yet,
    # or the last step when every step is valid.
    def furthest_step
      original_step = step
      steps.find do |step_name|
        self.step = step_name
        invalid?
      end || steps.last
    ensure
      self.step = original_step
      errors.clear
    end

    # A step can be opened once every step before it is valid.
    def step_reachable?(step_name)
      index = steps.index(step_name.to_s)
      !index.nil? && index <= steps.index(furthest_step)
    end

    def current_step
      steps.include?(step) ? step : steps.first
    end

    def next_step
      return if last_step? || !valid?

      shift_step(1)
    end

    def previous_step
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

    def steps_details
      self.class.steps_details
    end

    def step_title(step_name)
      detail = step_detail(step_name)
      (detail.is_a?(Hash) ? detail[:title] || detail["title"] : detail).presence || step_name.to_s
    end

    def step_description(step_name)
      detail = step_detail(step_name)
      detail[:description] || detail["description"] if detail.is_a?(Hash)
    end

    def current_step_index
      steps.index(current_step)
    end

    def persisted?
      false
    end

    private

    def step_detail(step_name)
      details = steps_details
      details[step_name.to_sym] || details[step_name.to_s]
    end

    def shift_step(delta)
      idx = current_step_index
      return unless idx

      new_index = idx + delta
      self.step = steps[new_index] if new_index >= 0 && new_index < steps.length
    end

    def merge_errors_from(record, fallback_message)
      count_before = errors.size
      record&.errors&.each { |error| errors.add(error.attribute, error.message) }
      errors.add(:base, fallback_message) if errors.size == count_before
    end
  end
end
