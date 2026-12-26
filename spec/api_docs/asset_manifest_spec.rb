# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::AssetManifest do
  describe ".fingerprint" do
    it "puts a short hash of the content before the extension" do
      name = described_class.fingerprint("css/docs.css", "a{}")
      expect(name).to match %r{\Acss/docs-\h{12}\.css\z}
      expect(described_class.fingerprint("css/docs.css", "a{}")).to eq name
      expect(described_class.fingerprint("css/docs.css", "b{}")).not_to eq name
    end
  end

  it "maps a plain asset path to its published one, through the file" do
    Dir.mktmpdir do |dir|
      path = Pathname(dir).join("assets.json")
      described_class.new(path:).write({"css/docs.css" => "css/docs-0123456789ab.css"})

      expect(described_class.new(path:)["css/docs.css"]).to eq "css/docs-0123456789ab.css"
    end
  end

  it "names the asset when the map does not have it" do
    manifest = described_class.new(paths: {})
    expect { manifest["css/nope.css"] }.to raise_error(described_class::Missing, /"css\/nope.css"/)
  end

  it "says how to make the map when its file is missing" do
    manifest = described_class.new(path: "/nope/assets.json")
    expect { manifest["css/docs.css"] }.to raise_error(described_class::Missing, /rake build/)
  end
end
