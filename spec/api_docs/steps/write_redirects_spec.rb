# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::WriteRedirects do
  def version(label) = APIDocs::GemSource::Version.new(label:, ref: "v#{label}.0")

  def library(label)
    instance_double(APIDocs::Doc::Library, gem_name: "dry-cli", version: label, overview_url: "/api/dry-cli/#{label}", namespaces: [])
  end

  let(:source) do
    APIDocs::GemSource.new(
      name: "dry-cli", repo: "dry-rb/dry-cli",
      versions: [version("1.4"), version("2.0")],
      released_minors: %w[0.7 1.3 1.4 2.0]
    )
  end
  let(:catalog) { APIDocs::Catalog.new([source]) }

  let(:manifest) do
    APIDocs::Manifest.new.tap do |m|
      %w[1.4 2.0].each { m.record(library(it)) }
    end
  end

  def write(dir, manifest: self.manifest)
    described_class.new(catalog:, manifest:, publish_dir: dir).call
    File.read(File.join(dir, "_redirects"))
  end

  it "sends the docs site's root to the landing page, then the exact rule before splat rules, in Netlify's format" do
    Dir.mktmpdir do |dir|
      redirects = nil
      expect { redirects = write(dir) }.to output(/✓ _redirects \(8 rules\)/).to_stdout

      expect(redirects).to eq(<<~REDIRECTS)
        /  /api  302
        /api/dry-cli  /api/dry-cli/2.0  302
        /api/dry-cli/latest  /api/dry-cli/2.0  302
        /api/dry-cli/latest/*  /api/dry-cli/2.0/:splat  302
        /api/dry-cli/1.3  /api/dry-cli/1.4  302
        /api/dry-cli/1.3/*  /api/dry-cli/1.4/:splat  302
        /api/dry-cli/0.7  /api/dry-cli/1.4  302
        /api/dry-cli/0.7/*  /api/dry-cli/1.4/:splat  302
      REDIRECTS
    end
  end

  it "sends an unbuilt minor newer than every built one to the newest" do
    Dir.mktmpdir do |dir|
      catalog = APIDocs::Catalog.new([source.with(released_minors: %w[1.4 2.0 2.1])])

      expect {
        described_class.new(catalog:, manifest:, publish_dir: dir).call
      }.to output.to_stdout

      expect(File.read(File.join(dir, "_redirects"))).to include "/api/dry-cli/2.1/*  /api/dry-cli/2.0/:splat  302"
    end
  end

  it "keeps the splat rules when only an older version rendered" do
    Dir.mktmpdir do |dir|
      only_old = APIDocs::Manifest.new.tap { it.record(library("1.4")) }

      redirects = nil
      expect {
        expect { redirects = write(dir, manifest: only_old) }.to output(/! no entry page for: dry-cli/).to_stderr
      }.to output(/7 rules/).to_stdout

      expect(redirects).not_to include "/api/dry-cli  "
      expect(redirects).to include "/api/dry-cli/1.3/*  /api/dry-cli/1.4/:splat  302"
    end
  end

  it "skips (and reports) gems without an entry page, but keeps the root rule" do
    Dir.mktmpdir do |dir|
      redirects = nil
      expect {
        expect { redirects = write(dir, manifest: APIDocs::Manifest.new) }.to output(/! no entry page for: dry-cli/).to_stderr
      }.to output(/1 rules/).to_stdout

      expect(redirects).to eq "/  /api  302\n"
    end
  end
end
