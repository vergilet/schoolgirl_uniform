# frozen_string_literal: true

require "schoolgirl_uniform/version"
require "schoolgirl_uniform/engine"
require "schoolgirl_uniform/storage"

# Classes under app/ (Wizard, BaseController, Uniformable, Carrier) are
# autoloaded by the host application through the engine.
module SchoolgirlUniform
  class << self
    # Default storage for every wizard, e.g. in config/initializers/schoolgirl_uniform.rb:
    #
    #   SchoolgirlUniform.storage = :cache
    #   SchoolgirlUniform.storage_options = { expires_in: 2.hours }
    #
    # Controllers can choose their own with `wizard_storage`.
    attr_writer :storage, :storage_options

    def storage
      @storage || :session
    end

    def storage_options
      @storage_options || {}
    end

    def deprecator
      @deprecator ||= ActiveSupport::Deprecation.new("3.0", "SchoolgirlUniform")
    end
  end
end
