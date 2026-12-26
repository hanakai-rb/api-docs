# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Checkout do
  subject(:checkout) { described_class.new(dir: "/scratch/checkouts") }

  describe "#path_for" do
    it "flattens the repo name into a single @-tagged directory" do
      expect(checkout.path_for("rom-rb/rom", "v5.4.2").to_s)
        .to eq "/scratch/checkouts/rom-rb-rom@v5.4.2"
    end
  end

  describe "cloning" do
    around do |example|
      Dir.mktmpdir { |dir| @dir = dir and example.run }
    end

    subject(:checkout) { described_class.new(dir: @dir, retries: NetworkHelpers.no_wait) }

    # Stands in for `git clone`: makes the target directory look cloned, except for refs named
    # "broken".
    def fake_git(cloned)
      allow(checkout).to receive(:run!) do |*cmd|
        ref, dest = cmd[cmd.index("--branch") + 1], cmd.last
        raise "clone failed" if ref == "broken"

        cloned << ref
        FileUtils.mkdir_p(File.join(dest, ".git"))
      end
    end

    it "#prefetch clones each distinct ref once, in parallel, and skips failures" do
      cloned = Thread::Queue.new
      fake_git(cloned)

      checkout.prefetch([["rom-rb/rom", "v5.4.3"], ["rom-rb/rom", "v5.4.3"], ["rom-rb/rom", "v4.2.1"], ["dry-rb/dry-cli", "broken"]], threads: 3)

      expect(Array.new(cloned.size) { cloned.pop }).to contain_exactly("v5.4.3", "v4.2.1")
      expect(checkout.path_for("rom-rb/rom", "v5.4.3").join(".git")).to be_directory
      expect(checkout.path_for("dry-rb/dry-cli", "broken")).not_to exist
    end

    it "#ensure reuses a prefetched checkout without cloning again" do
      cloned = Thread::Queue.new
      fake_git(cloned)
      checkout.prefetch([["rom-rb/rom", "v5.4.3"]])

      expect { checkout.ensure("rom-rb/rom", "v5.4.3") }.not_to output.to_stdout
      expect(cloned.size).to eq 1
    end

    it "#ensure tries a failed clone again" do
      attempts = 0
      allow(checkout).to receive(:run!) do |*cmd|
        attempts += 1
        raise "clone failed: connection reset" if attempts == 1

        FileUtils.mkdir_p(File.join(cmd.last, ".git"))
      end

      expect { checkout.ensure("rom-rb/rom", "v5.4.3") }
        .to output(/cloning/).to_stdout.and output(/git clone rom-rb\/rom @ v5.4.3 failed .*; trying again/).to_stderr
      expect(attempts).to eq 2
      expect(checkout.path_for("rom-rb/rom", "v5.4.3").join(".git")).to be_directory
    end

    it "#prune removes every checkout but the ones named, and half-made clones" do
      %w[rom-rb-rom@v5.4.3 rom-rb-rom@v5.4.2 dry-rb-dry-cli@v1.0.0 rom-rb-rom@v5.4.4.partial].each do
        FileUtils.mkdir_p(File.join(@dir, it, ".git"))
      end

      removed = checkout.prune([["rom-rb/rom", "v5.4.3"], ["dry-rb/dry-cli", "v1.0.0"]])

      expect(removed).to eq %w[rom-rb-rom@v5.4.2 rom-rb-rom@v5.4.4.partial]
      expect(Dir.children(@dir)).to contain_exactly("rom-rb-rom@v5.4.3", "dry-rb-dry-cli@v1.0.0")
    end

    it "#ensure clones (and says so) when there is no checkout yet" do
      fake_git([])

      expect { checkout.ensure("rom-rb/rom", "v5.4.3") }.to output("  cloning rom-rb/rom @ v5.4.3\n").to_stdout
      expect(checkout.path_for("rom-rb/rom", "v5.4.3").join(".git")).to be_directory
    end
  end
end
