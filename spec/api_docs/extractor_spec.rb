# frozen_string_literal: true

require "fileutils"
require "tmpdir"

RSpec.describe APIDocs::Extractor do
  # Extraction is the expensive part; do it once. The library is immutable plain data, so sharing it
  # across examples is safe.
  before(:context) { @library = FixtureGemHelpers.extract_fixture_gem }

  let(:library) { @library }
  let(:widget) { find("FixtureGem::Widget") }

  def find(path) = library.namespaces.find { it.path == path }

  def type(label, href = nil) = APIDocs::Doc::Link.new(label:, href:)

  it "builds a library carrying the gem's identity" do
    expect(library).to have_attributes(
      gem_name: "fixture_gem", version: "1.0",
      family: "dry", theme: "theme-dry", base_url: "/api/fixture_gem/1.0"
    )
  end

  describe "overview" do
    it "is the gem's entry page" do
      expect(library.overview_url).to eq "/api/fixture_gem/1.0"
    end

    it "carries the gemspec summary, the rendered README and links" do
      expect(library.overview).to have_attributes(
        description: "A miniature gem for the API docs specs.",
        source_url: "https://github.com/dry-rb/fixture_gem/tree/v1.0.0",
        rubygems_url: "https://rubygems.org/gems/fixture_gem"
      )
      expect(library.overview.readme_html).to start_with "<p>A gem that exists only to be documented.</p>"
    end

    it "is minimal for a gem with no README or gemspec" do
      Dir.mktmpdir do |dir|
        FileUtils.cp_r(File.join(FixtureGemHelpers::ROOT, "lib"), dir)
        source = FixtureGemHelpers.fixture_source
        overview = described_class.new(source:, version: source.versions.first).call(dir).overview

        expect(overview).to have_attributes(
          description: nil, readme_html: "", rubygems_url: "https://rubygems.org/gems/fixture_gem"
        )
      end
    end
  end

  it "detaches fully from YARD: the library survives a registry clear" do
    YARD::Registry.clear

    expect(widget.path).to eq "FixtureGem::Widget"
    expect(widget.docstring_html).to include "frobnicates"
  end

  describe "namespaces" do
    it "extracts one namespace per renderable class/module" do
      expect(library.namespaces.map(&:path)).to contain_exactly(
        "FixtureGem::Error", "FixtureGem::Helpers", "FixtureGem::Helpers::Extras::Formatter",
        "FixtureGem::Helpers::Mixin", "FixtureGem::Registry", "FixtureGem::Settings", "FixtureGem::Widget"
      )
    end

    it "parses nothing under a templates directory (generator templates are not the gem's API)" do
      expect(library.namespaces.map(&:path)).not_to include("ApplicationModel")
      expect(library.search_entries.map(&:name)).not_to include("ApplicationModel", "save")
    end

    it "gives no page to Ruby core classes that the gem reopens, nor to what sits under them" do
      paths = library.namespaces.map(&:path)
      expect(paths).not_to include("String", "String::WidgetFormat", "Numeric")
      expect(library.nav_nodes.map(&:path)).not_to include("String", "Numeric")
      expect(library.search_entries.map(&:name)).not_to include("String", "to_widget", "WidgetFormat", "WIDGET_UNIT")
    end

    it "describes the namespace kind and page URL" do
      expect(widget).to have_attributes(
        name: "Widget", kind: "class", kind_label: "Class",
        url: "/api/fixture_gem/1.0/fixturegem/widget"
      )
    end

    it "links a superclass that has a page" do
      expect(widget.superclass).to eq APIDocs::Doc::Link.new(
        label: "FixtureGem::Error", href: "/api/fixture_gem/1.0/fixturegem/error"
      )
    end

    it "leaves a superclass without a page unlinked (gating)" do
      error = find("FixtureGem::Error")
      expect(error.superclass).to eq APIDocs::Doc::Link.new(label: "StandardError", href: nil)
    end

    it "links mixins by full path" do
      expect(widget.mixins).to eq [
        APIDocs::Doc::Link.new(
          label: "FixtureGem::Helpers::Mixin", href: "/api/fixture_gem/1.0/fixturegem/helpers/mixin"
        )
      ]
    end

    it "picks the file matching the namespace path as primary" do
      expect(widget.primary_file).to eq "lib/fixture_gem/widget.rb"
    end

    it "carries the docstring's first sentence as plain text, for the meta description" do
      expect(widget.summary).to eq "A widget that frobnicates."
      expect(find("FixtureGem::Helpers::Extras::Formatter").summary)
        .to eq "A documented class two namespaces below its nearest visible ancestor."
    end

    it "links the primary definition on GitHub at the built tag" do
      expect(widget.source_url).to eq "https://github.com/dry-rb/fixture_gem/blob/v1.0.0/lib/fixture_gem/widget.rb#L7"
    end

    it "lists public child namespaces by bare name, collapsed ones left unlinked" do
      helpers = find("FixtureGem::Helpers")
      expect(helpers.children).to eq [
        APIDocs::Doc::Link.new(label: "Extras", href: nil),
        APIDocs::Doc::Link.new(label: "Mixin", href: "/api/fixture_gem/1.0/fixturegem/helpers/mixin")
      ]
    end
  end

  describe "cross-refs in docstrings" do
    it "links {Ref} to a rendered page" do
      expect(widget.docstring_html).to include(
        %(<a href="/api/fixture_gem/1.0/fixturegem/registry"><code>FixtureGem::Registry</code></a>)
      )
    end

    it "uses the custom label from {Ref label}" do
      expect(widget.docstring_html).to include(
        %(<a href="/api/fixture_gem/1.0/fixturegem/registry"><code>the registry</code></a>)
      )
    end

    it "renders a relative or root-relative markdown link as plain text, as it was written for another site" do
      html = find("FixtureGem::Helpers::Extras::Formatter").docstring_html
      expect(html).to include "written for another site: the guide\nand monads are dead here"
      expect(html).to include %(<a href="https://dry-rb.org">the site</a>)
      expect(html).to include %(<a href="#top">the top</a>)
    end

    it "renders an unresolvable {Ref} as plain text" do
      expect(widget.docstring_html).to include("FixtureGem::Missing::Ref")
      expect(widget.docstring_html).not_to include(%(Missing/Ref.html))
    end
  end

  describe "constants" do
    it "keeps public constants with their value, dropping @api private ones" do
      expect(widget.constants.map(&:name)).to eq ["DEFAULT_SIZE"]
      expect(widget.constants.first.value_html).to include("syntax-highlighting", ">3<")
    end

    it "treats `X = Class.new(...)` as a constant of its owner" do
      registry = find("FixtureGem::Registry")
      expect(registry.constants.map(&:name)).to eq ["NotFound"]
    end
  end

  describe "methods" do
    let(:build) { widget.class_methods.find { it.name == "build" } }
    let(:render) { widget.instance_methods.find { it.name == "render" } }
    let(:store) { widget.instance_methods.find { it.name == "[]=" } }

    it "separates class and instance methods, excluding private ones" do
      expect(widget.class_methods.map(&:name)).to eq ["build"]
      expect(widget.instance_methods.map(&:name)).to eq ["[]=", "draw", "render"]
    end

    it "builds signatures with parameters, defaults, and return types" do
      expect(build.signature).to eq ".build(size = nil) → FixtureGem::Widget"
      expect(render.signature).to eq "#render(io:, force: false)"
    end

    it "hex-escapes operator method anchors" do
      expect(store.anchor).to eq "5b5d3d-instance_method"
      expect(store.url).to eq "/api/fixture_gem/1.0/fixturegem/widget#5b5d3d-instance_method"
    end

    it "extracts @param, @return, and @raise tags with inline HTML text" do
      expect(build.params).to eq [
        APIDocs::Doc::Method::Param.new(name: "size", types: [type("Integer"), type("nil")], text_html: "the size to build at")
      ]
      expect(build.returns).to eq APIDocs::Doc::Method::Return.new(
        types: [type("FixtureGem::Widget", "/api/fixture_gem/1.0/fixturegem/widget")], text_html: "the new widget"
      )
      expect(build.raises).to eq [
        APIDocs::Doc::Method::Raise.new(
          types: [type("FixtureGem::Error", "/api/fixture_gem/1.0/fixturegem/error")], text_html: "when the size is negative"
        )
      ]
    end

    it "leaves returns nil when a method has no @return tag" do
      expect(render.returns).to be_nil
    end

    it "titles examples from their name, falling back to a plain 'Example'" do
      expect(build.examples.map(&:title)).to eq ["Example: Building a small widget"]
      expect(store.examples.map(&:title)).to eq ["Example"]
    end

    it "links each method's definition on GitHub at the built tag" do
      expect(build.source_url).to eq "https://github.com/dry-rb/fixture_gem/blob/v1.0.0/lib/fixture_gem/widget.rb#L23"
      expect(render.source_url).to eq "https://github.com/dry-rb/fixture_gem/blob/v1.0.0/lib/fixture_gem/widget.rb#L36"
    end

    it "records alias names" do
      expect(render.aliases).to eq ["draw"]
    end
  end

  describe "links to other catalog gems" do
    before(:context) do
      other_gems = APIDocs::PageIndex.new(
        "dry-configurable" => {"Dry::Configurable" => "/api/dry-configurable/1.4/dry/configurable"},
        "dry-struct" => {"Dry::Struct" => "/api/dry-struct/1.8/dry/struct"},
        "dry-types" => {"Dry::Types::Type" => "/api/dry-types/1.9/dry/types/type"}
      )
      source = FixtureGemHelpers.fixture_source
      @settings = described_class.new(source:, version: source.versions.first, other_gems:)
        .call(FixtureGemHelpers::ROOT).namespaces.find { it.path == "FixtureGem::Settings" }
    end

    let(:settings) { @settings }
    let(:read) { settings.instance_methods.first }

    it "links a superclass and a mixin that live in another gem" do
      expect(settings.superclass).to eq type("Dry::Struct", "/api/dry-struct/1.8/dry/struct")
      expect(settings.mixins).to eq [type("Dry::Configurable", "/api/dry-configurable/1.4/dry/configurable")]
    end

    it "links {Ref}s to another gem, and leaves unknown ones as text" do
      expect(settings.docstring_html).to include %(<a href="/api/dry-configurable/1.4/dry/configurable"><code>Dry::Configurable</code></a>)
      expect(settings.docstring_html).to include %(<a href="/api/dry-types/1.9/dry/types/type"><code>types</code></a>)
      expect(settings.docstring_html).to include "Unknown::Gem::Thing"
      expect(settings.docstring_html).not_to include "Unknown/Gem"
    end

    it "links tag types to another gem, and resolves relative types locally" do
      expect(read.params.first.types).to eq [type("Dry::Types::Type", "/api/dry-types/1.9/dry/types/type")]
      expect(read.returns.types).to eq [type("Registry", "/api/fixture_gem/1.0/fixturegem/registry")]
      expect(read.raises.first.types).to eq [type("Dry::Struct::Error")]
    end

    it "links nothing to other gems without an index" do
      expect(find("FixtureGem::Settings").superclass).to eq type("Dry::Struct")
    end
  end

  describe "nav + search" do
    it "builds a nested nav tree, page-less containers as url-less headings" do
      expect(library.nav_nodes.map(&:label)).to eq [
        "FixtureGem", "Error", "Helpers", "Extras::Formatter", "Mixin", "Registry", "Settings", "Widget"
      ]

      # The page-less top container is a single heading root with no link.
      top = library.nav_nodes.first
      expect(top).to have_attributes(path: "FixtureGem", depth: 0, url: nil)
    end

    it "indexes namespaces, constants, and methods for search, tagged by type" do
      expect(library.search_entries).to include(
        APIDocs::Doc::SearchEntry.new(
          name: "Widget", context: "FixtureGem", type: "class",
          url: "/api/fixture_gem/1.0/fixturegem/widget",
          snippet: "A widget that frobnicates."
        ),
        APIDocs::Doc::SearchEntry.new(
          name: "build", context: "FixtureGem::Widget", type: "class_method",
          url: "/api/fixture_gem/1.0/fixturegem/widget#build-class_method",
          snippet: "Builds a widget of the given size."
        ),
        APIDocs::Doc::SearchEntry.new(
          name: "DEFAULT_SIZE", context: "FixtureGem::Widget", type: "constant",
          url: "/api/fixture_gem/1.0/fixturegem/widget#DEFAULT_SIZE",
          snippet: "The size used when none is given."
        )
      )
    end

    it "never indexes anything private" do
      expect(library.search_entries.map(&:name)).not_to include("PrivateThing", "SECRET", "internals")
    end

    describe "snippets" do
      def entry(name) = library.search_entries.find { it.name == name && it.context == "FixtureGem::Registry" }

      it "renders inline markdown but no links, because a snippet is inside its result row's <a>" do
        expect(entry("lookup").snippet).to eq "Looks up a <code>Symbol</code> name, or a FixtureGem::Widget."
      end

      it "truncates long summaries at a word boundary" do
        snippet = entry("rebuild").snippet
        expect(snippet).to end_with "…"
        expect(snippet.length).to be <= 161
        expect(snippet).to start_with "Rebuilds the entire registry"
        expect(snippet).not_to match(/\s…\z/)
      end

      it "is nil for undocumented symbols" do
        expect(entry("clear").snippet).to be_nil
      end
    end
  end
end
