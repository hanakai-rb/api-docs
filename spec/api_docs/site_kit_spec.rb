# frozen_string_literal: true

RSpec.describe APIDocs::SiteKit do
  subject(:kit) { SiteKitHelpers.fixture_kit }

  it "reads the header, footer and head script" do
    expect(kit.header_html).to start_with %(<header class="hk-test-header)
    expect(kit.footer_html).to start_with %(<footer class="hk-test-footer">)
    expect(kit.scripts_html).to include %(localStorage.getItem("hk-color-scheme"))
  end

  it "leaves out the site's search modal, which follows the footer in the kit" do
    expect(kit.path("footer.html").read).to include "data-defo-pagefind-search"
    expect(kit.footer_html).to end_with "</footer>\n"
  end

  it "reads a family's animated logo, when the kit has one" do
    expect(kit.animated_logo_html("dry")).to start_with %(<svg class="anim-logo)
    expect(kit.animated_logo_html("hanami")).to be_nil
  end

  it "lists the site's repos in its order" do
    expect(kit.repos).to eq %w[dry-rb/dry-inflector hanakai-rb/rom hanami/hanami-router]
  end

  it "reads where the site's guides link to the docs" do
    links = kit.guide_links.for_page(gem_name: "fixture_gem", version: "1.1", newest: true)
    expect(links.map(&:url)).to eq %w[/learn/dry/fixture_gem/v1.1 /learn/hanami/v3.1/views]
    expect(kit.guide_links.references.size).to eq 6
  end

  it "has no guide links in a kit from before the site published guides.json" do
    expect(SiteKitHelpers.older_kit.guide_links.references).to eq []
  end

  it "stops with a clear message when guides.json is malformed" do
    Dir.mktmpdir do |dir|
      File.write("#{dir}/guides.json", %({"see_also": []}))

      expect { described_class.new(dir:).guide_links }.to raise_error(APIDocs::GuideLinks::Malformed, /guides.json has no "text_links"/)
    end
  end

  it "finds the kit's directories" do
    expect(kit.path("logos").join("rom.svg")).to be_file
  end

  it "says how to get the kit when it is missing" do
    missing = described_class.new(dir: "/nonexistent/site")

    expect { missing.header_html }.to raise_error(described_class::Missing, /header.html is missing.*rake build/)
    expect { missing.path("fonts") }.to raise_error(described_class::Missing, /fonts is missing/)
  end
end
