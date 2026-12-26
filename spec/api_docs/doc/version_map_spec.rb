# frozen_string_literal: true

RSpec.describe APIDocs::Doc::VersionMap do
  # Stand-ins with only the Doc::Library and Doc::Namespace fields the map reads.
  let(:fake_library) { Data.define(:version, :base_url, :overview_url, :namespaces) }
  let(:fake_namespace) { Data.define(:path) }

  def library(label, paths)
    fake_library.new(
      version: label, base_url: "/dry-cli/#{label}", overview_url: "/dry-cli/#{label}/",
      namespaces: paths.map { fake_namespace.new(path: it) }
    )
  end

  # 2.0 dropped Dry::CLI::Old and added Dry::CLI::New.
  let(:map) do
    described_class.for([library("1.4", %w[Dry::CLI Dry::CLI::Old]), library("2.0", %w[Dry::CLI Dry::CLI::New])])
  end

  def link(label, url, current) = APIDocs::Doc::VersionLink.new(label:, url:, current:)

  describe "#links" do
    it "links each version, newest first, to the same page when it has one" do
      expect(map.links(current: "1.4", page_path: "Dry::CLI")).to eq [
        link("2.0", "/dry-cli/2.0/dry/cli", false),
        link("1.4", "/dry-cli/1.4/dry/cli", true)
      ]
    end

    it "links a version without the page to its entry page, the overview" do
      expect(map.links(current: "2.0", page_path: "Dry::CLI::New")).to eq [
        link("2.0", "/dry-cli/2.0/dry/cli/new", true),
        link("1.4", "/dry-cli/1.4/", false)
      ]
    end

    it "links each version's overview from an overview page (no page path)" do
      expect(map.links(current: "2.0", page_path: nil)).to eq [
        link("2.0", "/dry-cli/2.0/", true),
        link("1.4", "/dry-cli/1.4/", false)
      ]
    end
  end

  describe "#newer_link" do
    it "links the newest version's same page from an older version" do
      expect(map.newer_link(current: "1.4", page_path: "Dry::CLI")).to eq link("2.0", "/dry-cli/2.0/dry/cli", false)
    end

    it "falls back to the newest version's entry page when the page is gone" do
      expect(map.newer_link(current: "1.4", page_path: "Dry::CLI::Old")).to eq link("2.0", "/dry-cli/2.0/", false)
    end

    it "is nil on the newest version" do
      expect(map.newer_link(current: "2.0", page_path: "Dry::CLI")).to be_nil
    end
  end

  it "keeps a version with no API pages: it still has its overview" do
    map = described_class.for([library("1.4", %w[Dry::CLI]), library("2.0", [])])

    expect(map.links(current: "1.4", page_path: "Dry::CLI").map(&:url)).to eq ["/dry-cli/2.0/", "/dry-cli/1.4/dry/cli"]
    expect(map.newer_link(current: "1.4", page_path: "Dry::CLI")).to eq link("2.0", "/dry-cli/2.0/", false)
  end

  describe "#canonical_url" do
    it "is the same page in the newest version when it has the page" do
      expect(map.canonical_url(current: "1.4", page_path: "Dry::CLI")).to eq "/dry-cli/2.0/dry/cli"
      expect(map.canonical_url(current: "2.0", page_path: "Dry::CLI")).to eq "/dry-cli/2.0/dry/cli"
    end

    it "is the page itself when the newest version lacks it" do
      expect(map.canonical_url(current: "1.4", page_path: "Dry::CLI::Old")).to eq "/dry-cli/1.4/dry/cli/old"
    end

    it "is the newest version's overview for any version's overview" do
      expect(map.canonical_url(current: "1.4", page_path: nil)).to eq "/dry-cli/2.0/"
    end
  end

  it "knows the newest version" do
    expect(map.newest?("2.0")).to be true
    expect(map.newest?("1.4")).to be false
  end
end
