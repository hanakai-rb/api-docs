# frozen_string_literal: true

require "json"
require "tmpdir"

RSpec.describe APIDocs::Steps::WriteSearchIndex do
  let(:version) { APIDocs::GemSource::Version.new(label: "1.9", ref: "v1.9.0") }
  let(:source) { APIDocs::GemSource.new(name: "dry-types", repo: "dry-rb/dry-types", versions: [version]) }
  let(:catalog) { APIDocs::Catalog.new([source]) }

  let(:per_gem_entries) do
    [
      {name: "Types", context: "Dry", type: "module", url: "/dry-types/1.9/Dry/Types.html", snippet: "The types."},
      {name: "call", context: "Dry::Types::Nominal", type: "instance_method", url: "/dry-types/1.9/Dry/Types/Nominal.html#call-instance_method"},
      {name: "VERSION", context: "Dry::Types", type: "constant", url: "/dry-types/1.9/Dry/Types.html#VERSION"}
    ]
  end

  def write_per_gem_index(dir, entries = per_gem_entries)
    write_index(dir, "dry-types", "1.9", entries)
  end

  def write_index(dir, gem, label, entries)
    out = File.join(dir, gem, label)
    FileUtils.mkdir_p(out)
    File.write(File.join(out, "search-index.json"), JSON.generate(entries))
  end

  def merged_index(dir)
    JSON.parse(File.read(File.join(dir, "search-index.json")))
  end

  let(:checkout) { APIDocs::Checkout.new(dir: "/nonexistent") }

  it "concatenates the per-gem entries verbatim, tagging each with its gem, after an entry for the gem" do
    Dir.mktmpdir do |dir|
      write_per_gem_index(dir)

      expect {
        described_class.new(catalog:, build_dir: dir, checkout:).call
      }.to output(/✓ search-index\.json \(4 entries from 1 gems\)/).to_stdout

      expect(merged_index(dir)).to eq [
        {"name" => "dry-types", "context" => "", "type" => "gem", "url" => "/api/dry-types/1.9", "gem" => "dry-types"},
        {"name" => "Types", "context" => "Dry", "type" => "module", "url" => "/dry-types/1.9/Dry/Types.html", "snippet" => "The types.", "gem" => "dry-types"},
        {"name" => "call", "context" => "Dry::Types::Nominal", "type" => "instance_method", "url" => "/dry-types/1.9/Dry/Types/Nominal.html#call-instance_method", "gem" => "dry-types"},
        {"name" => "VERSION", "context" => "Dry::Types", "type" => "constant", "url" => "/dry-types/1.9/Dry/Types.html#VERSION", "gem" => "dry-types"}
      ]
    end
  end

  it "merges only the gem's latest version, never an older one that was also rendered" do
    Dir.mktmpdir do |dir|
      two_versions = APIDocs::GemSource.new(
        name: "dry-inflector", repo: "dry-rb/dry-inflector",
        versions: [
          APIDocs::GemSource::Version.new(label: "1.2", ref: "v1.2.0"),
          APIDocs::GemSource::Version.new(label: "1.3", ref: "v1.3.1")
        ]
      )
      # RenderGems writes a per-gem index for each version, but only the latest (1.3) goes into the
      # merged, site-wide index.
      write_index(dir, "dry-inflector", "1.2", [{name: "OldOnly", context: "Dry", type: "class", url: "/dry-inflector/1.2/Dry/OldOnly.html"}])
      write_index(dir, "dry-inflector", "1.3", [{name: "NewOnly", context: "Dry", type: "class", url: "/dry-inflector/1.3/Dry/NewOnly.html"}])

      described_class.new(catalog: APIDocs::Catalog.new([two_versions]), build_dir: dir, checkout:).call

      merged = merged_index(dir)
      expect(merged.map { it["name"] }).to eq %w[dry-inflector NewOnly]
      expect(merged.map { it["url"] }).to eq %w[/api/dry-inflector/1.3 /dry-inflector/1.3/Dry/NewOnly.html]
    end
  end

  it "gives the gem's entry the gemspec summary, escaped, as its snippet" do
    Dir.mktmpdir do |dir|
      write_per_gem_index(dir)
      fixture_checkout = instance_double(APIDocs::Checkout, path_for: File.join(dir, "checkout"))
      FileUtils.mkdir_p(File.join(dir, "checkout"))
      File.write(File.join(dir, "checkout", "dry-types.gemspec"), <<~RUBY)
        Gem::Specification.new do |spec|
          spec.name = "dry-types"
          spec.version = "1.9.0"
          spec.summary = "Types & <coercions>"
          spec.authors = ["Test"]
        end
      RUBY

      expect { described_class.new(catalog:, build_dir: dir, checkout: fixture_checkout).call }.to output.to_stdout

      expect(merged_index(dir).first).to include("type" => "gem", "snippet" => "Types &amp; &lt;coercions&gt;")
    end
  end

  it "skips (and reports) gems whose index is missing, as in a build narrowed by GEMS" do
    Dir.mktmpdir do |dir|
      expect {
        expect {
          described_class.new(catalog:, build_dir: dir, checkout:).call
        }.to output(/! no search index for: dry-types/).to_stderr
      }.to output(/0 entries from 0 gems/).to_stdout

      expect(merged_index(dir)).to eq []
    end
  end
end
