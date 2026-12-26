# frozen_string_literal: true

RSpec.describe APIDocs::Views::OverviewPage do
  before(:context) do
    @library = FixtureGemHelpers.extract_fixture_gem
    @html = described_class.new.call(library: @library, versions: FixtureGemHelpers.version_map(@library), context: SiteKitHelpers.fixture_context).to_s
  end

  let(:library) { @library }
  let(:html) { @html }

  it "titles the page after the gem and version" do
    expect(html).to include "<title>fixture_gem 1.0 &middot; Hanakai API</title>"
    expect(html).to include %(<h1 class="text-4xl font-extrabold mb-4 tracking-tighter wrap-anywhere">fixture_gem</h1>)
  end

  it "shows the description and links that open in a new tab" do
    expect(html).to include "A miniature gem for the API docs specs."
    expect(html).to include %(<a href="https://github.com/dry-rb/fixture_gem/tree/v1.0.0" target="_blank" rel="noopener">)
    expect(html).to include %(<a href="https://rubygems.org/gems/fixture_gem" target="_blank" rel="noopener">)
  end

  it "describes the page with the gemspec summary and names itself as canonical" do
    expect(html).to include %(<meta name="description" content="A miniature gem for the API docs specs.">)
    expect(html).to include %(<link rel="canonical" href="https://hanakai.org/api/fixture_gem/1.0">)
  end

  it "describes a gem with no gemspec summary with a plain line" do
    library = @library.with(overview: @library.overview.with(description: nil))
    html = described_class.new.call(library:, versions: FixtureGemHelpers.version_map(library), context: SiteKitHelpers.fixture_context).to_s
    expect(html).to include %(<meta name="description" content="API documentation for fixture_gem 1.0.">)
  end

  it "embeds the README HTML" do
    expect(html).to include %(<h2 id="usage">Usage</h2>)
  end

  it "frames the README's code blocks with the site's copy button" do
    expect(html).to match %r{<div class="pre-wrapper" data-defo-copy-code>\s*<button type="button" class="pre-wrapper__button" aria-label="Copy">.*?</button>\s*<pre class="syntax-highlighting">}m
    expect(html.scan(%(<div class="pre-wrapper" data-defo-copy-code>)).size).to eq html.scan("<pre").size
  end

  it "shows the breadcrumb row: API alone, linked to the docs index" do
    row = html[%r{<nav aria-label="Breadcrumb".*?</nav>}m]
    expect(row.scan(/<a [^>]*>[^<]*<\/a>/)).to eq [%(<a class="hover:underline" href="/api">API</a>)]
    expect(row).not_to include %(<svg xmlns="http://www.w3.org/2000/svg" aria-hidden="true" class="fill-current -mt-0.5" height="16")
    expect(row).to include %(data-testid="version-select")
  end

  it "lists the README's headings in the On this page column, linked to their ids" do
    toc = html[%r{data-testid="toc".*?</nav>}m]
    expect(toc).to include %(data-defo-toc-scroll=)
    expect(toc).to include %(data-depth="0" href="#usage">Usage</a>)
  end

  it "has no column when the README has no headings and the gem has no guides" do
    library = @library.with(overview: @library.overview.with(headings: []))
    html = described_class.new.call(library:, versions: FixtureGemHelpers.version_map(library), context: SiteKitHelpers.context_without_guides).to_s
    expect(html).not_to include "toc-scrolling-panel"
  end

  describe "See also" do
    def see_also(page_html) = page_html[%r{<aside[^>]*data-testid="see-also".*?</aside>}m]

    def links(page_html) = see_also(page_html).scan(%r{href="([^"]+)"\s*>\s*([^<]+?)\s*</a>})

    it "lists the gem's own guide first, then the guides that name the gem, by their site URLs" do
      expect(links(html)).to eq [
        ["/learn/dry/fixture_gem/v1.0", "Fixture Gem"],
        ["/learn/hanami/v3.1/views", "Views"]
      ]
    end

    it "copies the site's block: a bordered aside, a mono heading, one group of guides" do
      block = see_also(html)
      expect(block).to include "rounded-lg border-2 border-(--hk-color-neutral-subtle) shadow-xs"
      expect(block).to match %r{<h2\s+id="see-also-heading"\s+class="\s+font-mono uppercase text-xs font-semibold tracking-wide text-primary}
      expect(block).to include %(aria-labelledby="see-also-heading")
      expect(block).to include %(<h3 class="text-sm text-neutral-subtle mb-2">Guides</h3>)
      expect(block).not_to include "API reference"
    end

    it "sits under the description and links, above the README, outside the prose" do
      expect(html.index("RubyGems</a>")).to be < html.index(%(data-testid="see-also"))
      expect(html.index(%(data-testid="see-also"))).to be < html.index(%(<h2 id="usage">))
      expect(html).to match %r{</p>\s*</div>\s*<aside}
    end

    it "is the first entry in the On this page column, before the README's headings, linked to the whole block" do
      toc = html[%r{data-testid="toc".*?</nav>}m]
      expect(toc.scan(/href="#([^"]+)"/).flatten.first(2)).to eq %w[see-also usage]
      expect(see_also(html)).to match %r{\A<aside\s+class="[^"]*"\s+id="see-also"}
    end

    it "is left out when the gem has no guides" do
      html = described_class.new.call(library:, versions: FixtureGemHelpers.version_map(library), context: SiteKitHelpers.context_without_guides).to_s
      expect(html).not_to include %(data-testid="see-also")
      expect(html).not_to include %(href="#see-also")
    end

    it "shows guides linked at latest on the newest version only" do
      old = FixtureGemHelpers.extract_fixture_gem(label: "0.9")
      old_html = described_class.new.call(library: old, versions: FixtureGemHelpers.version_map(old, @library), context: SiteKitHelpers.fixture_context).to_s
      expect(links(old_html)).to eq [["/learn/dry/fixture_gem/v1.1", "Fixture Gem"]]
    end
  end

  it "highlights the overview row in the sidebar" do
    expect(html).to match %r{font-bold text-primary[^>]*href="/api/fixture_gem/1\.0">Overview<}
  end

  context "with several versions built" do
    before(:context) do
      @old = FixtureGemHelpers.extract_fixture_gem(label: "0.9")
      versions = FixtureGemHelpers.version_map(@old, @library)
      @old_html = described_class.new.call(library: @old, versions:, context: SiteKitHelpers.fixture_context).to_s
    end

    it "lists each version's overview in the picker, newest first" do
      links = @old_html.scan(%r{href="(/api/fixture_gem/[^"]+)">v([\d.]+)}).map(&:reverse)
      expect(links).to eq [["1.0", "/api/fixture_gem/1.0"], ["0.9", "/api/fixture_gem/0.9"]]
    end

    it "names the newest version's overview as canonical" do
      expect(@old_html).to include %(<link rel="canonical" href="https://hanakai.org/api/fixture_gem/1.0">)
    end

    it "shows the old-version banner, linking to the newest overview" do
      expect(@old_html).to include %(data-testid="version-banner")
      expect(@old_html).to include %(href="/api/fixture_gem/1.0">View latest -&gt;</a>)
    end

    it "shows no banner on the newest version" do
      expect(html).not_to include "version-banner"
    end
  end

  context "for a gem with no pages beyond the overview" do
    let(:html) do
      empty = library.with(namespaces: [], nav_nodes: [], search_entries: [])
      described_class.new.call(library: empty, versions: FixtureGemHelpers.version_map(empty), context: SiteKitHelpers.fixture_context).to_s
    end

    it "leaves out the search box and the class tree" do
      expect(html).not_to include %(id="hk-search")
      expect(html).not_to include "Classes &amp; modules"
      expect(html).to include ">Overview<"
    end
  end
end
