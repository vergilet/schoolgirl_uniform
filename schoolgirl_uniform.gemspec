# frozen_string_literal: true

require_relative "lib/schoolgirl_uniform/version"

Gem::Specification.new do |spec|
  spec.name          = "schoolgirl_uniform"
  spec.version       = SchoolgirlUniform::VERSION
  spec.authors       = ["YaroslavO"]
  spec.email         = ["osyaroslav@gmail.com"]

  spec.summary       = "Multistep form for Rails apps."
  spec.description   = "Multistep form concept for Rails projects. " \
                       "Allows to create complex forms for a few models simultaneously. " \
                       "Supports selectable per step validations without data persistence into db."
  spec.homepage      = "https://github.com/vergilet/schoolgirl_uniform"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["{app,config,lib}/**/*", "LICENSE.txt", "README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "actionpack", ">= 7.1", "< 9.0"
  spec.add_dependency "activemodel", ">= 7.1", "< 9.0"
  spec.add_dependency "railties", ">= 7.1", "< 9.0"
end
