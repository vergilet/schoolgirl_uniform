# frozen_string_literal: true

require "schoolgirl_uniform/version"
require "schoolgirl_uniform/engine"
require "schoolgirl_uniform/storage"
require "schoolgirl_uniform/result"

# SchoolgirlUniform::Wizard and SchoolgirlUniform::Uniformable live under app/
# and are autoloaded by the host application through the engine.
module SchoolgirlUniform
  # Raised by finished_result when the wizard was finished but the form's
  # #save! didn't call finish_with.
  class ResultNotSet < StandardError
  end

  # Its name in 3.2. Deprecated: rescue ResultNotSet.
  IdentifierNotSet = ResultNotSet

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
      @deprecator ||= ActiveSupport::Deprecation.new("4.0", "SchoolgirlUniform")
    end

    # Deletes drafts of the :database store that no wizard reads any more, and
    # returns how many. Run it regularly, e.g. `bin/rails
    # schoolgirl_uniform:purge_drafts` from cron, or in Solid Queue's
    # config/recurring.yml:
    #
    #   purge_wizard_drafts:
    #     command: "SchoolgirlUniform.purge_expired_drafts"
    #     schedule: every day at 4am
    #
    # Drafts are deleted once they are older than the longest expires_in of
    # the :database store (the default in SchoolgirlUniform.storage_options,
    # and every controller's wizard_storage), so no wizard loses answers it
    # would still read. Nothing is deleted if one of them never expires
    # (expires_in: nil). Pass older_than: to choose yourself.
    def purge_expired_drafts(older_than: :configured)
      older_than = longest_draft_lifetime if older_than == :configured
      return 0 if older_than.nil?

      Storage::Database.new(expires_in: older_than).purge_expired
    end

    private

    # nil when a :database wizard never expires its drafts.
    def longest_draft_lifetime
      lifetimes = database_storage_configs.map do |_type, options|
        (options || {}).symbolize_keys.fetch(:expires_in, Storage::Database::DEFAULT_EXPIRES_IN)
      end
      return Storage::Database::DEFAULT_EXPIRES_IN if lifetimes.empty?

      lifetimes.include?(nil) ? nil : lifetimes.max
    end

    # The global storage setting and every wizard controller's wizard_storage,
    # where they use the :database store.
    def database_storage_configs
      Rails.application.eager_load! unless Rails.application.config.eager_load
      controller_configs = AbstractController::Base.descendants.filter_map do |controller|
        controller.wizard_storage_config if controller.respond_to?(:wizard_storage_config)
      end

      [[storage, storage_options], *controller_configs].select do |type, _options|
        %i[database active_record].include?(type)
      end
    end
  end
end
