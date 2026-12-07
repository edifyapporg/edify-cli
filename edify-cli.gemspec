require_relative "lib/edify/version"

Gem::Specification.new do |spec|
  spec.name = "edify-cli"
  spec.version = Edify::VERSION
  spec.authors = ["Mark Oveson"]
  spec.summary = "Command-line client for the Edify API"
  spec.description = "Ask an Edify server about speakers, music and meetings from the command line, plan " \
                     "meetings, talks and songs, and pause speaking invitations, using a personal access token. " \
                     "Changes are previewed unless given --commit. Readable tables by default, JSON with --json."
  spec.homepage = "https://github.com/edifyapporg/edify-cli"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 4.0"

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["lib/**/*.rb", "exe/*", "CHANGELOG.md", "LICENSE.md", "README.md"]
  spec.bindir = "exe"
  spec.executables = ["edify"]
  spec.require_paths = ["lib"]

  spec.add_dependency "thor", "~> 1.3"
end
