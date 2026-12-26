# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::WriteSitemap do
  def version(label) = APIDocs::GemSource::Version.new(label:, ref: "v#{label}.0")

  def library(label, paths)
    namespaces = paths.map { instance_double(APIDocs::Doc::Namespace, url: "/api/dry-cli/#{label}/#{it}") }
    instance_double(APIDocs::Doc::Library, gem_name: "dry-cli", version: label, overview_url: "/api/dry-cli/#{label}", namespaces:)
  end

  let(:source) { APIDocs::GemSource.new(name: "dry-cli", repo: "dry-rb/dry-cli", versions: [version("1.4"), version("2.0")]) }
  let(:failed) { APIDocs::GemSource.new(name: "dry-core", repo: "dry-rb/dry-core", versions: [version("1.1")]) }
  let(:catalog) { APIDocs::Catalog.new([source, failed]) }
  let(:manifest) do
    APIDocs::Manifest.new.tap do |m|
      m.record(library("1.4", %w[dry/cli dry/cli/old]))
      m.record(library("2.0", %w[dry/cli]))
    end
  end

  def write(origin: "https://hanakai.org")
    Dir.mktmpdir do |dir|
      expect {
        described_class.new(catalog:, manifest:, build_dir: dir, origin:).call
      }.to output(/sitemap\.xml/).to_stdout
      return File.read(File.join(dir, "sitemap.xml"))
    end
  end

  it "lists the landing page and each gem's newest version, by absolute URL" do
    expect(write.scan(%r{<loc>([^<]+)</loc>}).flatten).to eq [
      "https://hanakai.org/api",
      "https://hanakai.org/api/dry-cli/2.0",
      "https://hanakai.org/api/dry-cli/2.0/dry/cli"
    ]
  end

  it "is a sitemaps.org urlset" do
    xml = write
    expect(xml).to start_with %(<?xml version="1.0" encoding="UTF-8"?>)
    expect(xml).to include %(<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">)
  end

  it "uses the origin it is given" do
    expect(write(origin: "https://staging.example")).to include "<loc>https://staging.example/api/dry-cli/2.0</loc>"
  end
end
