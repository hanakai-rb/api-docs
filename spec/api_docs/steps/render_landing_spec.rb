# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::RenderLanding do
  let(:version) { APIDocs::GemSource::Version.new(label: "1.9", ref: "v1.9.0") }
  let(:documented) { APIDocs::GemSource.new(name: "dry-types", repo: "dry-rb/dry-types", versions: [version]) }
  let(:failed) { APIDocs::GemSource.new(name: "hanami-rspec", repo: "hanami/hanami-rspec", versions: [version]) }
  let(:catalog) { APIDocs::Catalog.new([documented, failed]) }
  let(:checkout) { APIDocs::Checkout.new(dir: "/nonexistent") }

  let(:manifest) do
    APIDocs::Manifest.new.tap do |m|
      m.record(instance_double(APIDocs::Doc::Library, gem_name: "dry-types", version: "1.9", overview_url: "/api/dry-types/1.9", namespaces: []))
    end
  end

  it "links each rendered gem to its overview page, and a gem that failed to render to its source" do
    Dir.mktmpdir do |dir|
      path = File.join(dir, "index.html")
      step = described_class.new(catalog:, manifest:, checkout:, context: SiteKitHelpers.fixture_context)
      expect { step.call(path:) }.to output(/✓ landing page/).to_stdout

      html = File.read(path)
      expect(html).to include %(<header class="hk-test-header)
      expect(html).to include %(href="/api/dry-types/1.9")
      expect(html).to include %(href="https://github.com/hanami/hanami-rspec" target="_blank" rel="noopener")
      expect(html).to include %(<span class="sr-only">Source on GitHub</span>)
    end
  end
end
