# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::RenderGems do
  let(:source) { FixtureGemHelpers.fixture_source }
  let(:catalog) { APIDocs::Catalog.new([source]) }
  let(:checkout) { instance_double(APIDocs::Checkout, prefetch: nil, ensure: FixtureGemHelpers::ROOT) }
  let(:page_writer) { APIDocs::PageWriter.new(context: SiteKitHelpers.fixture_context) }

  def build!(dir, strict: false)
    step = described_class.new(
      catalog:,
      build_dir: File.join(dir, "build"),
      checkout:,
      page_writer:,
      manifest_path: File.join(dir, "manifest.json"),
      strict:
    )
    expect { step.call }.to output(/✓ fixture_gem 1\.0 \(8 pages\)/).to_stdout
  end

  it "writes the overview page, a page per namespace, the search index, and the manifest" do
    Dir.mktmpdir do |dir|
      build!(dir)

      expect(File).to exist(File.join(dir, "build/fixture_gem/1.0.html"))
      expect(File).to exist(File.join(dir, "build/fixture_gem/1.0/fixturegem/widget.html"))
      expect(File).to exist(File.join(dir, "build/fixture_gem/1.0/fixturegem/helpers/mixin.html"))
      expect(File).to exist(File.join(dir, "build/fixture_gem/1.0/search-index.json"))

      manifest = APIDocs::Manifest.load(path: File.join(dir, "manifest.json"))
      expect(manifest.entry_url("fixture_gem", "1.0")).to eq "/api/fixture_gem/1.0"
    end
  end

  it "removes the gems, versions and pages that the catalog no longer builds, and keeps the assets" do
    Dir.mktmpdir do |dir|
      build = Pathname(dir).join("build")
      stale = [
        "fixture_gem/0.8.html", "fixture_gem/0.8/fixturegem/old.html", "fixture_gem/1.0/fixturegem/gone.html", "old_gem/1.0.html"
      ]
      kept = ["assets/css/docs.css", "sitemap.xml", "search-index.json"]
      (stale + kept).each do |path|
        build.join(path).dirname.mkpath
        build.join(path).write("")
      end

      build!(dir)

      stale.each { expect(build.join(it)).not_to exist }
      expect(build.join("old_gem")).not_to exist
      kept.each { expect(build.join(it)).to exist }
      expect(build.join("fixture_gem/1.0/fixturegem/widget.html")).to exist
      expect(build.join("fixture_gem/0.8")).not_to exist
    end
  end

  it "removes the unused checkouts first, only when asked (a full build)" do
    allow(checkout).to receive(:prune).and_return(["dry-rb-fixture_gem@v0.9.0"])
    Dir.mktmpdir do |dir|
      build!(dir)
      expect(checkout).not_to have_received(:prune)

      step = described_class.new(
        catalog:, checkout:, page_writer:, prune_checkouts: true,
        build_dir: File.join(dir, "build"), manifest_path: File.join(dir, "manifest.json")
      )
      expect { step.call }.to output(/removed 1 unused checkout\(s\): dry-rb-fixture_gem@v0.9.0/).to_stdout
      expect(checkout).to have_received(:prune).with([["dry-rb/fixture_gem", "v1.0.0"]])
    end
  end

  it "clones every version's checkout up front, in build order" do
    Dir.mktmpdir do |dir|
      build!(dir)

      expect(checkout).to have_received(:prefetch).with([["dry-rb/fixture_gem", "v1.0.0"]])
    end
  end

  context "with several versions" do
    let(:source) do
      FixtureGemHelpers.fixture_source.with(
        versions: [
          APIDocs::GemSource::Version.new(label: "0.9", ref: "v0.9.0"),
          APIDocs::GemSource::Version.new(label: "1.0", ref: "v1.0.0")
        ]
      )
    end

    it "renders each version, oldest first, and links the old one to the newest" do
      Dir.mktmpdir do |dir|
        step = described_class.new(
          catalog:, checkout:, page_writer:,
          build_dir: File.join(dir, "build"),
          manifest_path: File.join(dir, "manifest.json")
        )
        expect { step.call }.to output(/✓ fixture_gem 0\.9 .*\n  ✓ fixture_gem 1\.0 /).to_stdout

        old_page = File.read(File.join(dir, "build/fixture_gem/0.9/fixturegem/widget.html"))
        new_page = File.read(File.join(dir, "build/fixture_gem/1.0/fixturegem/widget.html"))
        expect(old_page).to include %(href="/api/fixture_gem/1.0/fixturegem/widget">View latest)
        expect(new_page).not_to include "version-banner"

        manifest = APIDocs::Manifest.load(path: File.join(dir, "manifest.json"))
        expect(manifest.entry_url("fixture_gem", "0.9")).to eq "/api/fixture_gem/0.9"
      end
    end
  end

  context "when a gem fails to render" do
    let(:checkout) { instance_double(APIDocs::Checkout, prefetch: nil) }

    before do
      allow(checkout).to receive(:ensure).and_raise("network exploded")
    end

    def attempt(dir, strict:)
      described_class.new(
        catalog:,
        build_dir: File.join(dir, "build"),
        checkout:,
        page_writer:,
        manifest_path: File.join(dir, "manifest.json"),
        strict:
      ).call
    end

    it "reports and carries on by default" do
      Dir.mktmpdir do |dir|
        expect {
          expect { attempt(dir, strict: false) }.to output(/1 gem\(s\) failed to render: fixture_gem/).to_stderr
        }.to output(/Rendering 1 gems/).to_stdout
      end
    end

    it "removes the gem's old pages and leaves it out of the manifest" do
      Dir.mktmpdir do |dir|
        old_page = Pathname(dir).join("build/fixture_gem/1.0.html")
        old_page.dirname.mkpath
        old_page.write("old")

        expect {
          expect { attempt(dir, strict: false) }.to output(/failed/).to_stderr
        }.to output(/Rendering/).to_stdout

        expect(Pathname(dir).join("build/fixture_gem")).not_to exist
        manifest = APIDocs::Manifest.load(path: File.join(dir, "manifest.json"))
        expect(manifest.entry_url("fixture_gem", "1.0")).to be_nil
      end
    end

    it "removes the gem's old pages under strict mode too" do
      Dir.mktmpdir do |dir|
        old_page = Pathname(dir).join("build/fixture_gem/1.0.html")
        old_page.dirname.mkpath
        old_page.write("old")

        expect {
          expect {
            expect { attempt(dir, strict: true) }.to raise_error(described_class::Failed)
          }.to output(/failed/).to_stderr
        }.to output(/Rendering/).to_stdout

        expect(Pathname(dir).join("build/fixture_gem")).not_to exist
      end
    end

    it "raises in strict mode" do
      Dir.mktmpdir do |dir|
        expect {
          expect {
            expect { attempt(dir, strict: true) }.to raise_error(described_class::Failed)
          }.to output(/failed/).to_stderr
        }.to output(/Rendering/).to_stdout
      end
    end
  end
end
