# frozen_string_literal: true

module SchoolgirlUniform
  module Uniformable
    extend ActiveSupport::Concern

    included do
      include ActiveModel::Model
      include ActiveModel::Attributes
    end

    class_methods do
      def steps(*step_list)
        list = step_list.flatten.map(&:to_s).freeze
        raise ArgumentError, "#{name}.steps needs at least one step" if list.empty?

        @defined_steps = list
        attribute :step, :string, default: list.first

        list.each do |step_name|
          helper_method_name = "#{step_name}?"
          next if method_defined?(helper_method_name)

          define_method(helper_method_name) { current_step == step_name }
        end
      end

      def defined_steps
        return @defined_steps if defined?(@defined_steps) && @defined_steps

        superclass.respond_to?(:defined_steps) ? superclass.defined_steps : []
      end

      def steps_details
        defined_steps.to_h { |step| [step.to_sym, step] }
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
      details = steps_details
      details[step_name.to_sym] || details[step_name.to_s] || step_name
    end

    def current_step_index
      steps.index(current_step)
    end

    def persisted?
      false
    end

    private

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
