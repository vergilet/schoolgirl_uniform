# frozen_string_literal: true

require "schoolgirl_uniform/version"
require "schoolgirl_uniform/engine"

# Classes under app/ (Wizard, BaseController, Uniformable, Carrier) are
# autoloaded by the host application through the engine.
module SchoolgirlUniform
  def self.deprecator
    @deprecator ||= ActiveSupport::Deprecation.new("3.0", "SchoolgirlUniform")
  end
end
