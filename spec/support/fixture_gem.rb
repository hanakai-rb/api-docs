# frozen_string_literal: true

require "logger"
require "yard"

# Helpers for specs that need a parsed YARD registry / extracted library for the fixture gem under
# spec/fixtures/gems/fixture_gem.
module FixtureGemHelpers
  ROOT = File.expand_path("../fixtures/gems/fixture_gem", __dir__)

  module_function

  def fixture_source
    APIDocs::GemSource.new(
      name: "fixture_gem",
      repo: "dry-rb/fixture_gem",
      family: "dry",
      versions: [APIDocs::GemSource::Version.new(label: "1.0", ref: "v1.0.0")]
    )
  end

  # Parses the fixture gem into the (global) YARD registry and returns the renderable namespaces.
  # For specs that test YARD-level logic directly.
  def parse_fixture_gem
    YARD::Registry.clear
    YARD::Logger.instance.level = Logger::ERROR
    Dir.chdir(ROOT) { YARD.parse(APIDocs::Extractor.source_files(["lib/**/*.rb"])) }
    APIDocs::Extractor::Namespaces.renderable(YARD::Registry.all(:class, :module))
  end

  # The fully extracted Doc::Library for the fixture gem, as version `label`.
  def extract_fixture_gem(label: "1.0")
    version = APIDocs::GemSource::Version.new(label:, ref: "v#{label}.0")
    APIDocs::Extractor.new(source: fixture_source, version:).call(ROOT)
  end

  # A Doc::VersionMap of the given libraries (oldest first).
  def version_map(*libraries)
    APIDocs::Doc::VersionMap.for(libraries)
  end
end
