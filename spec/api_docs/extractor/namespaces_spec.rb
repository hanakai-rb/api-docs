# frozen_string_literal: true

RSpec.describe APIDocs::Extractor::Namespaces do
  # Parse once for the whole group. These specs only read the registry.
  before(:context) { @renderable = FixtureGemHelpers.parse_fixture_gem }

  let(:renderable) { @renderable }

  def at(path) = YARD::Registry.at(path)

  describe ".renderable" do
    it "keeps documented classes and modules" do
      expect(renderable.map(&:path)).to contain_exactly(
        "FixtureGem::Error",
        "FixtureGem::Helpers",
        "FixtureGem::Helpers::Extras::Formatter",
        "FixtureGem::Helpers::Mixin",
        "FixtureGem::Registry",
        "FixtureGem::Settings",
        "FixtureGem::Widget"
      )
    end

    it "drops Ruby core classes the gem reopens" do
      expect(renderable.map(&:path)).not_to include("String", "String::WidgetFormat", "Numeric")
    end

    it "drops @api private namespaces" do
      expect(renderable.map(&:path)).not_to include("FixtureGem::PrivateThing")
    end
  end

  describe ".ruby_core?" do
    it "is true for a Ruby core class the gem reopens, and for what sits under it" do
      expect(described_class.ruby_core?(at("String"))).to be true
      expect(described_class.ruby_core?(at("String::WidgetFormat"))).to be true
      expect(described_class.ruby_core?(at("Numeric"))).to be true
    end

    it "is false for the gem's own top-level namespace" do
      expect(described_class.ruby_core?(at("FixtureGem"))).to be false
      expect(described_class.ruby_core?(at("FixtureGem::Widget"))).to be false
    end

    it "knows Ruby's core constants, not the gems this process has loaded" do
      expect(described_class.ruby_core_constants).to include("Object", "Kernel", "Comparable")
      expect(described_class.ruby_core_constants).not_to include("Dry", "Hanami", "YARD", "APIDocs")
    end
  end

  describe ".collapsible?" do
    it "collapses a pass-through module that only holds children" do
      expect(described_class.collapsible?(at("FixtureGem"))).to be true
    end

    it "keeps a module with a public constant of its own" do
      expect(described_class.collapsible?(at("FixtureGem::Helpers"))).to be false
    end

    it "never collapses a class, even an empty one" do
      expect(described_class.collapsible?(at("FixtureGem::Error"))).to be false
    end
  end

  describe ".private?" do
    it "is true for @api private objects and Ruby-private methods" do
      expect(described_class.private?(at("FixtureGem::PrivateThing"))).to be true
      expect(described_class.private?(at("FixtureGem::Widget#internals"))).to be true
      expect(described_class.private?(at("FixtureGem::Widget::SECRET"))).to be true
    end

    it "is false for public documented objects" do
      expect(described_class.private?(at("FixtureGem::Widget"))).to be false
      expect(described_class.private?(at("FixtureGem::Widget#render"))).to be false
    end
  end

  describe ".nav_nodes" do
    subject(:nodes) { described_class.nav_nodes(renderable) }

    it "nests the tree, headings for page-less containers and merged single-child chains" do
      expect(nodes.map { it.slice(:depth, :label) }).to eq [
        # `FixtureGem` has no page but branches, so it's a heading over its children.
        {depth: 0, label: "FixtureGem"},
        {depth: 1, label: "Error"},
        {depth: 1, label: "Helpers"},
        # `Helpers::Extras` holds only `Formatter`, so it merges into one row.
        {depth: 2, label: "Extras::Formatter"},
        {depth: 2, label: "Mixin"},
        {depth: 1, label: "Registry"},
        {depth: 1, label: "Settings"},
        {depth: 1, label: "Widget"}
      ]
    end
  end
end
