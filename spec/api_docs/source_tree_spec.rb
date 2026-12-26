# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::SourceTree do
  subject(:tree) { described_class.new(source: FixtureGemHelpers.fixture_source, path: FixtureGemHelpers::ROOT) }

  it "reads the README and the gemspec" do
    expect(tree.readme).to include "# Fixture Gem"
    expect(tree.summary).to eq "A miniature gem for the API docs specs."
    expect(tree.published_name).to eq "fixture_gem"
  end

  it "finds a monorepo gem's directory from its lib glob" do
    source = APIDocs::GemSource.new(name: "rom", repo: "rom-rb/rom", lib_globs: ["core/lib/**/*.rb"], readme: "core/README.md")
    tree = described_class.new(source:, path: "/nonexistent")

    expect(tree.gem_dir).to eq "core"
    expect(tree.readme_dir).to eq "core"
    expect(tree.gem_dir).to eq "core"
  end

  it "is nil-safe when the checkout has no README or gemspec" do
    Dir.mktmpdir do |dir|
      tree = described_class.new(source: FixtureGemHelpers.fixture_source, path: dir)

      expect(tree.readme).to be_nil
      expect(tree.summary).to be_nil
      expect(tree.published_name).to eq "fixture_gem"
      expect(tree.gem_dir).to eq "."
    end
  end
end
