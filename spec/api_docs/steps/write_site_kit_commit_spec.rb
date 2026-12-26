# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::WriteSiteKitCommit do
  around do |example|
    Dir.mktmpdir do |dir|
      @tmp = Pathname(dir)
      example.run
    end
  end

  let(:build_dir) { @tmp.join("build/api") }
  let(:file) { build_dir.join("site-kit.txt") }
  let(:sha) { "0123456789abcdef0123456789abcdef01234567" }

  # A kit directory with the commit file, or without it when `commit` is nil.
  def kit(commit)
    dir = @tmp.join("kit-#{commit || "local"}").tap(&:mkpath)
    dir.join(APIDocs::SiteKit::COMMIT_FILE).write("#{commit}\n") if commit
    APIDocs::SiteKit.new(dir:)
  end

  def write(commit, log:)
    expect { described_class.new(build_dir:, kit: kit(commit)).call }.to output(log).to_stdout
  end

  it "writes the kit's full commit SHA on one line" do
    write(sha, log: /✓ site-kit.txt \(kit commit 0123456\)/)

    expect(file.read).to eq "#{sha}\n"
  end

  it "removes an earlier file when the kit is local, with no commit" do
    write(sha, log: /site-kit.txt/)
    write(nil, log: /no site-kit.txt: the site kit is local/)

    expect(file).not_to exist
  end
end
