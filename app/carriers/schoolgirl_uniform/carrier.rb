# frozen_string_literal: true

module SchoolgirlUniform
  class Carrier
    attr_reader :current_step_path, :previous_step_path

    def initialize(form, paths = {})
      @form = form
      @current_step_path = paths[:current]
      @previous_step_path = paths[:previous]
    end

    private

    attr_reader :form
  end
end
