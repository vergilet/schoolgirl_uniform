# frozen_string_literal: true

require_relative "lib/schoolgirl_uniform/version"

Gem::Specification.new do |spec|
  spec.name          = "schoolgirl_uniform"
  spec.version       = SchoolgirlUniform::VERSION
  spec.authors       = ["YaroslavO"]
  spec.email         = ["osyaroslav@gmail.com"]

  spec.summary       = "Multistep forms (wizards) for Rails, with views or a JSON API."
  spec.description   = "Multistep forms for Rails. One form object can fill several models at once, " \
                       "each step has its own fields and validations, and nothing is written to the " \
                       "database until the last step is submitted. Answers between steps are kept in " \
                       "the session, a cache, Redis or the database."
  spec.homepage      = "https://github.com/vergilet/schoolgirl_uniform"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["documentation_uri"] = "#{spec.homepage}/wiki"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["{app,config,lib}/**/*", "LICENSE.txt", "README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "actionpack", ">= 7.1", "< 9.0"
  spec.add_dependency "activemodel", ">= 7.1", "< 9.0"
  spec.add_dependency "globalid", "~> 1.0"
  spec.add_dependency "railties", ">= 7.1", "< 9.0"
end
