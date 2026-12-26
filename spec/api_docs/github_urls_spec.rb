# frozen_string_literal: true

RSpec.describe APIDocs::GitHubUrls do
  subject(:github) { described_class.new(repo: "rom-rb/rom", ref: "v5.4.3") }

  it "builds file URLs, with an optional line" do
    expect(github.blob("core/lib/rom.rb")).to eq "https://github.com/rom-rb/rom/blob/v5.4.3/core/lib/rom.rb"
    expect(github.blob("core/lib/rom.rb", line: 12)).to eq "https://github.com/rom-rb/rom/blob/v5.4.3/core/lib/rom.rb#L12"
  end

  it "builds directory URLs, the repo root for blank or '.'" do
    expect(github.tree("core")).to eq "https://github.com/rom-rb/rom/tree/v5.4.3/core"
    expect(github.tree(".")).to eq "https://github.com/rom-rb/rom/tree/v5.4.3"
    expect(github.tree).to eq "https://github.com/rom-rb/rom/tree/v5.4.3"
  end

  it "builds raw file URLs for images" do
    expect(github.raw("logo.png")).to eq "https://raw.githubusercontent.com/rom-rb/rom/v5.4.3/logo.png"
  end
end
