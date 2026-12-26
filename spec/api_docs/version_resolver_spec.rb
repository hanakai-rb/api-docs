# frozen_string_literal: true

RSpec.describe APIDocs::VersionResolver do
  subject(:resolver) { described_class.new }

  let(:source) { APIDocs::GemSource.new(name: "dry-inflector", repo: "dry-rb/dry-inflector") }

  def stub_tags(*tags)
    allow(resolver).to receive(:remote_tags).and_return(tags)
  end

  def version(label, ref) = APIDocs::GemSource::Version.new(label:, ref:)

  def rule(config) = APIDocs::VersionRule.parse(config)

  def resolve(rule_config = {"minors" => 1})
    resolver.call(source.with(version_rule: rule(rule_config)))
  end

  # The tags of hanami/hanami, cut down.
  let(:hanami_tags) do
    %w[v0.9.2 v1.3.5 v2.0.3 v2.2.0.rc1 v2.2.1 v2.3.0 v2.3.2 v3.0.0.rc1 v3.0.3 v3.1.0.rc1 v3.1.0]
  end

  it "picks the latest stable version, labeled by its minor series" do
    stub_tags("v1.0.0", "v1.1.0", "v1.1.1", "v0.9.0")

    expect(resolve.versions).to eq [version("1.1", "v1.1.1")]
  end

  it "minors: N builds the newest N minors at their newest patches, oldest first" do
    stub_tags(*hanami_tags)

    expect(resolve("minors" => 3).versions).to eq [
      version("2.3", "v2.3.2"), version("3.0", "v3.0.3"), version("3.1", "v3.1.0")
    ]
  end

  it "majors: N builds the newest minor of each of the newest N majors" do
    stub_tags("v0.7.0", "v1.3.0", "v1.4.0", "v1.4.1", "v2.0.0.rc1", "v2.0.0")

    expect(resolve("majors" => 2).versions).to eq [version("1.4", "v1.4.1"), version("2.0", "v2.0.0")]
  end

  it "never builds 0.x when the gem has a 1.x or later" do
    stub_tags("v0.14.0", "v0.15.0", "v1.9.2")

    expect(resolve("majors" => 2).versions).to eq [version("1.9", "v1.9.2")]
    expect(resolve("minors" => 3).versions).to eq [version("1.9", "v1.9.2")]
  end

  it "builds the newest 0.x minor of a gem with only 0.x releases" do
    stub_tags("v0.4.0", "v0.4.1", "v0.5.0")

    expect(resolve("minors" => 3).versions).to eq [version("0.5", "v0.5.0")]
  end

  it "since: builds nothing below the floor" do
    stub_tags(*hanami_tags)

    expect(resolve("minors" => 3, "since" => "3.0").versions).to eq [
      version("3.0", "v3.0.3"), version("3.1", "v3.1.0")
    ]
  end

  it "builds the newest minor (with a warning) when every release is below the floor" do
    stub_tags("v1.2.0", "v1.3.0")

    resolution = nil
    expect { resolution = resolve("minors" => 3, "since" => "2.0") }
      .to output(/dry-inflector: its version rule matches no release; building v1.3.0/).to_stderr
    expect(resolution.versions).to eq [version("1.3", "v1.3.0")]
  end

  describe "a gem that follows another" do
    let(:leader) do
      APIDocs::GemSource.new(name: "hanami", repo: "hanami/hanami", version_rule: rule("minors" => 3, "since" => "2.0"))
    end
    let(:follower) do
      APIDocs::GemSource.new(
        name: "hanami-mailer", repo: "hanami/hanami-mailer", version_rule: APIDocs::VersionRule::Follow.new(leader:)
      )
    end

    def stub_follower_tags(*tags)
      allow(resolver).to receive(:remote_tags).with(leader.github_url).and_return(hanami_tags)
      allow(resolver).to receive(:remote_tags).with(follower.github_url).and_return(tags)
    end

    it "builds the minors its leader builds, at its own newest patches" do
      stub_follower_tags("v1.3.3", "v2.2.0", "v2.3.0", "v3.0.1", "v3.1.0", "v3.1.2")

      expect(resolver.call(follower).versions).to eq [
        version("2.3", "v2.3.0"), version("3.0", "v3.0.1"), version("3.1", "v3.1.2")
      ]
    end

    it "leaves out a leader's minor that it does not have, and builds no minor the leader does not" do
      stub_follower_tags("v1.3.3", "v3.0.1", "v3.1.0", "v3.2.0")

      expect(resolver.call(follower).versions).to eq [version("3.0", "v3.0.1"), version("3.1", "v3.1.0")]
    end

    it "builds its newest minor (with a warning) when it shares no minor with its leader" do
      stub_follower_tags("v0.9.0", "v1.3.3")

      resolution = nil
      expect { resolution = resolver.call(follower) }.to output(/hanami-mailer: its version rule matches no release/).to_stderr
      expect(resolution.versions).to eq [version("1.3", "v1.3.3")]
    end
  end

  it "lists every released stable minor, built or not, oldest first" do
    stub_tags(*hanami_tags)

    expect(resolve("minors" => 3).released_minors).to eq %w[0.9 1.3 2.0 2.2 2.3 3.0 3.1]
  end

  it "ignores tags that are not versions" do
    stub_tags("list", "v1.0.0")

    expect(resolve.versions.first.ref).to eq "v1.0.0"
  end

  it "accepts tags without a v prefix" do
    stub_tags("0.2.0")

    expect(resolve.versions).to eq [version("0.2", "0.2.0")]
  end

  it "prefers an older stable over a newer prerelease" do
    stub_tags("v1.0.0", "v2.0.0.beta1")

    expect(resolve.versions.first.ref).to eq "v1.0.0"
  end

  it "falls back to the newest prerelease (with a warning) when no stable exists" do
    stub_tags("v4.0.0.alpha1", "v4.0.0.alpha2")

    resolution = nil
    expect { resolution = resolve }.to output(/no stable release/).to_stderr
    expect(resolution.versions).to eq [version("4.0", "v4.0.0.alpha2")]
    expect(resolution.released_minors).to eq []
  end

  it "raises when the repo has no tags at all" do
    stub_tags

    expect { resolve }.to raise_error(/No tags found/)
  end

  it "reads each repo's tags once, even for several gems" do
    stub_tags("v5.4.3")
    changeset = source.with(name: "rom-changeset", repo: "rom-rb/rom")

    resolver.call(source.with(name: "rom", repo: "rom-rb/rom"))
    resolver.call(changeset)

    expect(resolver).to have_received(:remote_tags).once
  end

  describe "reading the tags" do
    subject(:resolver) { described_class.new(retries: NetworkHelpers.no_wait) }

    let(:ok) { instance_double(Process::Status, success?: true) }
    let(:failed) { instance_double(Process::Status, success?: false) }
    let(:listing) { "abc123\trefs/tags/v1.0.0\ndef456\trefs/tags/v1.1.0\n" }

    it "asks git again when `git ls-remote` fails" do
      allow(Open3).to receive(:capture3).and_return(["", "connection reset", failed], [listing, "", ok])

      resolution = nil
      expect { resolution = resolve }.to output(/git ls-remote .* failed .*connection reset.*; trying again/).to_stderr
      expect(resolution.versions).to eq [version("1.1", "v1.1.0")]
      expect(Open3).to have_received(:capture3).twice
    end

    it "fails after three retries" do
      allow(Open3).to receive(:capture3).and_return(["", "connection reset", failed])

      expect { expect { resolve }.to raise_error(/git ls-remote failed/) }.to output.to_stderr
      expect(Open3).to have_received(:capture3).exactly(4).times
    end
  end
end
