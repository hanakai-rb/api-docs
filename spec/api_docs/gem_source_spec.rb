# frozen_string_literal: true

RSpec.describe APIDocs::GemSource do
  subject(:source) { described_class.new(name: "dry-types", repo: "dry-rb/dry-types") }

  it "derives org, repo basename and GitHub URL from the repo, and family and theme from the name" do
    expect(source).to have_attributes(
      org: "dry-rb",
      repo_basename: "dry-types",
      family: "dry",
      theme: "theme-dry",
      github_url: "https://github.com/dry-rb/dry-types"
    )
  end

  describe "family" do
    def family_of(name, repo) = described_class.new(name:, repo:).family

    it "comes from the gem name, not the GitHub org" do
      expect(family_of("rom-sql", "hanakai-rb/rom-sql")).to eq "rom"
      expect(family_of("rom", "hanakai-rb/rom")).to eq "rom"
      expect(family_of("hanami", "hanami/hanami")).to eq "hanami"
      expect(family_of("hanami-view", "hanami/view")).to eq "hanami"
      expect(family_of("dry-types", "dry-rb/dry-types")).to eq "dry"
    end

    it "needs the whole prefix" do
      expect { family_of("romantic", "hanakai-rb/romantic") }.to raise_error(ArgumentError, /romantic: no family/)
      expect { family_of("dryer", "dry-rb/dryer") }.to raise_error(ArgumentError, /no family/)
    end

    it "can be given when the name does not tell" do
      expect(described_class.new(name: "fixture_gem", repo: "acme/fixture_gem", family: "dry").theme).to eq "theme-dry"
    end
  end

  describe "#latest" do
    let(:stable) { described_class::Version.new(label: "1.9", ref: "v1.9.1") }
    let(:edge) { described_class::Version.new(label: "edge", ref: "main") }

    it "prefers the newest stable minor over edge" do
      expect(source.with(versions: [stable, edge]).latest).to eq stable
    end

    it "falls back to edge when nothing else is available" do
      expect(source.with(versions: [edge]).latest).to eq edge
    end
  end

  describe "unbuilt minors" do
    let(:v14) { described_class::Version.new(label: "1.4", ref: "v1.4.1") }
    let(:v20) { described_class::Version.new(label: "2.0", ref: "v2.0.0") }
    let(:built) { source.with(versions: [v14, v20], released_minors: %w[0.7 1.3 1.4 2.0]) }

    it "lists released minors that are not built, oldest first" do
      expect(built.unbuilt_minors).to eq %w[0.7 1.3]
    end

    it "stands in the next newer built minor for an unbuilt one" do
      expect(built.nearest_built("0.7")).to eq v14
      expect(built.nearest_built("1.3")).to eq v14
      expect(built.nearest_built("1.10")).to eq v20
    end

    it "stands in the newest when no built minor is newer" do
      expect(built.nearest_built("2.1")).to eq v20
    end
  end
end
