# frozen_string_literal: true

require "json"
require "open3"
require "tmpdir"

RSpec.describe APIDocs::Steps::FetchSiteKit do
  around do |example|
    Dir.mktmpdir { |dir| @tmp = Pathname(dir) and example.run }
  end

  let(:fixture_dir) { SiteKitHelpers::DIR }
  let(:fixture_manifest) { JSON.parse(File.read(File.join(fixture_dir, "manifest.json"))) }
  let(:kit_dir) { @tmp.join("site-kit") }
  # Where the git source makes its temporary clones.
  let(:clones_dir) { @tmp.join("clones") }

  # Git with no global or system config, so that the owner's settings (a signing key, hooks) do not
  # change the specs.
  def git_env = {
    "GIT_CONFIG_GLOBAL" => File::NULL, "GIT_CONFIG_NOSYSTEM" => "1",
    "GIT_AUTHOR_NAME" => "Site CI", "GIT_AUTHOR_EMAIL" => "ci@example.com",
    "GIT_COMMITTER_NAME" => "Site CI", "GIT_COMMITTER_EMAIL" => "ci@example.com"
  }

  def git(dir, *args)
    out, status = Open3.capture2e(git_env, "git", "-C", dir.to_s, *args)
    raise "git #{args.join(" ")} failed: #{out}" unless status.success?

    out
  end

  # A copy of the fixture kit in a new directory, with `files` changed (path → contents; nil removes
  # the file) and `symlinks` added (path → target).
  def kit_copy(files: {}, symlinks: {})
    dir = @tmp.join("kit-#{rand(1 << 32)}")
    FileUtils.cp_r("#{fixture_dir}/.", dir)
    files.each { |path, data| data.nil? ? FileUtils.rm(dir.join(path)) : dir.join(path).tap { it.dirname.mkpath }.write(data) }
    symlinks.each { |path, target| File.symlink(target, dir.join(path)) }
    dir
  end

  # A git repo whose orphan `site-kit` branch holds a kit (see kit_copy), in one commit, as the
  # site's CI makes it. Returns its path.
  def kit_repo(...)
    repo = kit_copy(...)
    git(repo, "init", "--quiet", "--initial-branch=site-kit")
    git(repo, "add", "--all")
    git(repo, "commit", "--quiet", "-m", "Site kit from site commit 7a4dd8c")
    repo
  end

  def checkout = APIDocs::Checkout.new(retries: NetworkHelpers.no_wait)

  def git_source(repo, branch: "site-kit", checkout: self.checkout)
    described_class::GitSource.new(repo: repo.to_s, branch:, checkout:, tmp_dir: clones_dir)
  end

  def step(source) = described_class.new(source:, kit_dir:)

  def fetch(source, log: /✓ site kit/)
    expect { step(source).call }.to output(log).to_stdout
    kit_dir
  end

  def fails(source, message)
    expect { step(source).call }.to raise_error(described_class::Error, message)
    expect(kit_dir).not_to exist
    expect(Pathname("#{kit_dir}.partial")).not_to exist
  end

  def clones = clones_dir.exist? ? clones_dir.children : []

  describe "from the kit's branch" do
    it "clones the branch, copies the kit, records the kit's commit, and removes the clone" do
      repo = kit_repo
      sha = git(repo, "rev-parse", "HEAD").strip
      log = /✓ site kit \(format 1, kit commit #{sha[0, 7]} "Site kit from site commit 7a4dd8c", 16 files\) from #{repo}#site-kit → #{kit_dir}\n/

      kit = fetch(git_source(repo), log:)

      expect(kit.glob("**/*", File::FNM_DOTMATCH).select(&:file?).map { it.relative_path_from(kit).to_s }.sort)
        .to eq (fixture_manifest["files"] + ["manifest.json", ".commit"]).sort
      expect(APIDocs::SiteKit.new(dir: kit).commit).to eq sha
      expect(kit.join("header.html").read).to eq File.read(File.join(fixture_dir, "header.html"))
      expect(kit.join("css/tailwind.css").read).not_to include "@source"
      expect(clones).to be_empty
    end

    it "clones a file:// URL too" do
      repo = kit_repo
      expect(fetch(git_source("file://#{repo}")).join("header.html")).to exist
    end

    it "makes a new clone on each build, so a new kit commit arrives" do
      repo = kit_repo
      fetch(git_source(repo))
      repo.join("header.html").write("<header>new</header>")
      git(repo, "commit", "--quiet", "--all", "-m", "Site kit from site commit 8b5ee9d")

      fetch(git_source(repo), log: /"Site kit from site commit 8b5ee9d"/)
      expect(kit_dir.join("header.html").read).to eq "<header>new</header>"
      expect(APIDocs::SiteKit.new(dir: kit_dir).commit).to eq git(repo, "rev-parse", "HEAD").strip
    end

    it "refuses a symlink in the branch, naming it" do
      fails(git_source(kit_repo(symlinks: {"evil-link" => "header.html"})), /has evil-link, which is not a regular file \(a symlink\)/)
      expect(clones).to be_empty
    end

    it "refuses a file that the manifest does not list, naming it" do
      fails(git_source(kit_repo(files: {"js/extra.js" => ""})), %r{has files that its manifest does not list: js/extra.js})
    end

    it "refuses a kit that lacks a file that the manifest lists, naming it" do
      fails(git_source(kit_repo(files: {"footer.html" => nil})), /lacks files that its manifest lists: footer.html/)
    end

    it "stops with the repo and the branch when the branch does not exist, and removes the clone" do
      repo = kit_repo
      expect {
        fails(git_source(repo, branch: "no-such-branch"), /cannot clone the site kit from #{repo} \(branch no-such-branch\):.*no-such-branch/m)
      }.to output(/git clone .* @ no-such-branch failed/).to_stderr
      expect(clones).to be_empty
    end

    it "tries a failed clone again" do
      repo = kit_repo
      checkout = self.checkout
      attempts = 0
      allow(checkout).to receive(:run!).and_wrap_original do |original, *cmd|
        raise "command failed (git clone): connection reset" if cmd.include?("clone") && (attempts += 1) == 1

        original.call(*cmd)
      end

      expect { fetch(git_source(repo, checkout:)) }.to output(/failed \(command failed \(git clone\): connection reset\); trying again in 1s/).to_stderr
      expect(attempts).to eq 2
      expect(clones).to be_empty
    end
  end

  describe "from a directory" do
    def dir_source(...) = described_class::DirSource.new(dir: kit_copy(...))

    it "copies the kit, less the Tailwind build lines, as a local kit" do
      kit = fetch(described_class::DirSource.new(dir: fixture_dir), log: /✓ site kit \(format 1, local kit, 16 files\) from #{fixture_dir} →/)

      expect(kit.join("header.html").read).to eq File.read(File.join(fixture_dir, "header.html"))
      css = kit.join("css/tailwind.css").read
      expect(css).not_to include %(@import "tailwindcss")
      expect(css).not_to include "@source"
      expect(css).to include "/* A test kit's Tailwind setup. */"
    end

    it "records no commit, because a local kit has none" do
      kit_dir.mkpath
      kit_dir.join(APIDocs::SiteKit::COMMIT_FILE).write("0" * 40)

      kit = fetch(described_class::DirSource.new(dir: fixture_dir))

      expect(APIDocs::SiteKit.new(dir: kit).commit).to be_nil
    end

    it "replaces an older kit, and keeps it when the new one fails" do
      kit_dir.join("js").mkpath
      kit_dir.join("js/chunk-OLD.js").write("")
      fetch(described_class::DirSource.new(dir: fixture_dir))
      expect(kit_dir.join("js/chunk-OLD.js")).not_to exist

      expect { step(dir_source(files: {"js/extra.js" => ""})).call }.to raise_error(described_class::Error)
      expect(kit_dir.join("header.html")).to exist
      expect(Pathname("#{kit_dir}.partial")).not_to exist
    end

    it "makes the same checks as for a branch" do
      fails(dir_source(files: {".DS_Store" => ""}), /has files that its manifest does not list: .DS_Store/)
      fails(dir_source(symlinks: {"evil-link" => "/etc/passwd"}), /has evil-link, which is not a regular file \(a symlink\)/)
    end

    it "refuses a kit with too many files, or too many bytes" do
      stub_const("#{described_class}::MAX_FILES", 5)
      fails(dir_source, /has more than 5 files/)

      stub_const("#{described_class}::MAX_FILES", 1_000)
      stub_const("#{described_class}::MAX_BYTES", 2_000)
      fails(dir_source, /is too large: more than/)
    end

    it "refuses a kit format that it does not know" do
      fails(dir_source(files: {"manifest.json" => JSON.generate(fixture_manifest.merge("format" => 2))}), /format 2; this build knows format 1/)
    end

    it "refuses a manifest that lists an unsafe path" do
      fails(dir_source(files: {"manifest.json" => JSON.generate(fixture_manifest.merge("files" => ["../evil.txt"]))}), %r{lists an unsafe path: "../evil.txt"})
    end

    it "refuses a kit whose listed Tailwind build line is not in its file" do
      lines = {"css/tailwind.css" => ["@source \"../../elsewhere\";"]}
      fails(dir_source(files: {"manifest.json" => JSON.generate(fixture_manifest.merge("tailwind_build_lines" => lines))}), %r{css/tailwind.css has no line})
    end

    it "stops when there is no such directory" do
      fails(described_class::DirSource.new(dir: "/nonexistent/kit"), %r{cannot read the site kit in /nonexistent/kit: there is no such directory})
    end
  end

  describe ".source" do
    it "reads SITE_KIT_DIR when it is set" do
      expect(described_class.source(env: {"SITE_KIT_DIR" => "/kit", "SITE_KIT_REPO" => "/repo"}))
        .to eq described_class::DirSource.new(dir: "/kit")
    end

    it "clones SITE_KIT_BRANCH of SITE_KIT_REPO, by default the site's site-kit branch" do
      expect(described_class.source(env: {"SITE_KIT_DIR" => ""}).to_s).to eq "https://github.com/hanakai-rb/site.git#site-kit"
      expect(described_class.source(env: {"SITE_KIT_REPO" => "/tmp/kit.git", "SITE_KIT_BRANCH" => "test"}).to_s).to eq "/tmp/kit.git#test"
    end
  end
end
