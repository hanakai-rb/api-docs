# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Catalog do
  subject(:catalog) { described_class.load(kit:, path: fixture_path) }

  let(:kit) { SiteKitHelpers.fixture_kit }
  let(:fixture_path) { File.expand_path("../fixtures/catalog.yml", __dir__) }

  describe ".load" do
    it "builds a gem for each repo that the site lists, in its order, with the additions expanded in place" do
      expect(catalog.sources.map(&:name)).to eq %w[dry-inflector rom rom-changeset hanami-router]
    end

    it "names gems after the repo basename unless overridden" do
      expect(catalog.sources.first).to have_attributes(name: "dry-inflector", repo: "dry-rb/dry-inflector")
    end

    it "keeps the repo name that the site lists, for clones and tags" do
      expect(catalog.sources.select { it.name.start_with?("rom") }.map(&:repo)).to all eq "hanakai-rb/rom"
    end

    it "takes each gem's family from its name" do
      expect(catalog.sources.map(&:family)).to eq %w[dry rom rom hanami]
    end

    it "stops on an addition for a repo that the site does not list" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "catalog.yml")
        File.write(path, "repos:\n  rom-rb/rom-http:\n    - versions: {minors: 1}\n")

        expect { described_class.load(kit:, path:) }
          .to raise_error(ArgumentError, /repos that the site does not list: rom-rb\/rom-http/)
      end
    end

    it "applies defaults for lib globs, readme, and versions" do
      expect(catalog.sources.first).to have_attributes(
        lib_globs: ["lib/**/*.rb"],
        readme: "README.md",
        versions: [],
        released_minors: []
      )
    end

    describe "version rules" do
      def rule_for(name) = catalog.sources.find { it.name == name }.version_rule

      it "gives each gem its family's rule" do
        expect(rule_for("hanami-router")).to eq APIDocs::VersionRule.new(kind: "minors", count: 3)
        expect(rule_for("dry-inflector")).to eq APIDocs::VersionRule.new(kind: "majors", count: 2)
      end

      it "lets a gem override its family's rule" do
        expect(rule_for("rom-changeset")).to eq APIDocs::VersionRule.new(kind: "majors", count: 1)
      end

      it "falls back to the default rule for a family without one" do
        expect(rule_for("rom")).to eq APIDocs::VersionRule.default
      end
    end

    describe "a gem that follows another" do
      def load_with(rom_rule:, changeset_rule:, only: nil)
        Dir.mktmpdir do |dir|
          path = File.join(dir, "catalog.yml")
          File.write(path, <<~YAML)
            repos:
              hanakai-rb/rom:
                - gem: rom
                  versions: #{rom_rule}
                - gem: rom-changeset
                  versions: #{changeset_rule}
          YAML

          described_class.load(kit:, path:, only:)
        end
      end

      it "gets its leader's source in place of the leader's name" do
        catalog = load_with(rom_rule: "{majors: 1}", changeset_rule: "{follow: rom}")
        rom, changeset = catalog.sources.select { it.name.start_with?("rom") }

        expect(changeset.version_rule).to eq APIDocs::VersionRule::Follow.new(leader: rom)
      end

      it "keeps its leader when `only` leaves the leader out of the catalog" do
        catalog = load_with(rom_rule: "{majors: 1}", changeset_rule: "{follow: rom}", only: "rom-changeset")

        expect(catalog.sources.map(&:name)).to eq ["rom-changeset"]
        expect(catalog.sources.first.version_rule.leader).to have_attributes(
          name: "rom", version_rule: APIDocs::VersionRule.new(kind: "majors", count: 1)
        )
      end

      it "stops when the leader is not a gem the site lists" do
        expect { load_with(rom_rule: "{majors: 1}", changeset_rule: "{follow: rom-sql}") }
          .to raise_error(ArgumentError, /rom-changeset follows rom-sql, which the site does not list/)
      end

      it "stops when the leader has no version rule of its own" do
        expect { load_with(rom_rule: "{follow: rom}", changeset_rule: "{follow: rom}") }
          .to raise_error(ArgumentError, /follows rom, which has no version rule of its own/)
      end
    end

    it "keeps per-entry overrides" do
      rom = catalog.sources.find { it.name == "rom" }
      expect(rom).to have_attributes(lib_globs: ["core/lib/**/*.rb"], readme: "core/README.md")
    end

    context "with only:" do
      it "narrows to a comma-separated list of names" do
        narrowed = described_class.load(kit:, path: fixture_path, only: "rom, dry-inflector")
        expect(narrowed.sources.map(&:name)).to eq %w[dry-inflector rom]
      end

      it "narrows to an array of names" do
        narrowed = described_class.load(kit:, path: fixture_path, only: %w[hanami-router])
        expect(narrowed.sources.map(&:name)).to eq %w[hanami-router]
      end

      it "keeps everything for nil or blank" do
        expect(described_class.load(kit:, path: fixture_path, only: nil).sources.size).to eq 4
        expect(described_class.load(kit:, path: fixture_path, only: "").sources.size).to eq 4
      end
    end
  end

  describe "#resolve_versions" do
    let(:version) { APIDocs::GemSource::Version.new(label: "9.9", ref: "v9.9.0") }
    let(:resolver) { instance_double(APIDocs::VersionResolver) }

    before do
      resolution = APIDocs::VersionResolver::Resolution.new(versions: [version], released_minors: %w[9.8 9.9])
      allow(resolver).to receive(:call).and_return(resolution)
    end

    it "returns a new catalog whose sources carry the resolved versions and released minors" do
      resolved = catalog.resolve_versions(resolver:)

      expect(resolved).not_to be catalog
      expect(resolved.sources.map(&:versions)).to all eq [version]
      expect(resolved.sources.map(&:released_minors)).to all eq %w[9.8 9.9]
    end

    it "leaves the original catalog untouched" do
      catalog.resolve_versions(resolver:)

      expect(catalog.sources.map(&:versions)).to all be_empty
    end

    it "resolves each gem with its own rule, even when gems share a repo" do
      catalog.resolve_versions(resolver:)

      # The resolver reads hanakai-rb/rom's tags once (see its spec), but rom and rom-changeset may
      # pick different versions from them.
      expect(resolver).to have_received(:call).exactly(4).times
    end
  end

  describe "#by_family" do
    it "groups gems by family in the site's canonical order" do
      expect(catalog.by_family.map(&:first)).to eq %w[hanami dry rom]
    end
  end
end
