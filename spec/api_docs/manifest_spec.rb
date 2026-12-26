# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Manifest do
  subject(:manifest) { described_class.new }

  let(:library) do
    instance_double(
      APIDocs::Doc::Library, gem_name: "rom", version: "5.4", overview_url: "/rom/5.4/",
      namespaces: [instance_double(APIDocs::Doc::Namespace, url: "/rom/5.4/ROM/Relation.html")]
    )
  end

  it "records each rendered gem version's entry page: its overview" do
    manifest.record(library)

    expect(manifest.entry_url("rom", "5.4")).to eq "/rom/5.4/"
  end

  it "has no entry page for a gem version that was not rendered" do
    manifest.record(library)

    expect(manifest.entry_url("rom", "5.3")).to be_nil
    expect(manifest.entry_url("unknown", "1.0")).to be_nil
  end

  it "records every page of each rendered gem version, the overview first" do
    manifest.record(library)

    expect(manifest.page_urls("rom", "5.4")).to eq ["/rom/5.4/", "/rom/5.4/ROM/Relation.html"]
    expect(manifest.page_urls("rom", "5.3")).to eq []
  end

  it "names the gems that rendered" do
    expect(manifest.gem_names).to eq []
    manifest.record(library)

    expect(manifest.gem_names).to eq ["rom"]
  end

  describe "#write / .load" do
    it "round-trips through the JSON file" do
      Dir.mktmpdir do |dir|
        path = File.join(dir, "manifest.json")
        manifest.record(library)
        manifest.write(path:)

        loaded = described_class.load(path:)
        expect(loaded.entry_url("rom", "5.4")).to eq "/rom/5.4/"
        expect(loaded.page_urls("rom", "5.4")).to eq ["/rom/5.4/", "/rom/5.4/ROM/Relation.html"]
      end
    end

    it "aborts with guidance when the file is missing" do
      expect {
        described_class.load(path: "/nope/manifest.json")
      }.to raise_error(SystemExit).and output(/run `rake build` first/).to_stderr
    end
  end
end
