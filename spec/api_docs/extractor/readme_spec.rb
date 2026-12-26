# frozen_string_literal: true

RSpec.describe APIDocs::Extractor::Readme do
  subject(:readme) { described_class.new(github:, dir:) }

  let(:github) { APIDocs::GitHubUrls.new(repo: "dry-rb/fixture_gem", ref: "v1.0.0") }
  let(:dir) { "." }
  let(:html) { readme.html(File.read(File.join(FixtureGemHelpers::ROOT, "README.md"))) }

  it "renders the README's markdown" do
    expect(html).to include "<p>A gem that exists only to be documented.</p>"
    expect(html).to include %(<h2 id="usage">Usage</h2>)
  end

  it "drops the leading H1, so the page heading is not doubled" do
    expect(html).not_to include "<h1"
    expect(html).not_to include "Fixture Gem"
  end

  it "drops the badge rows at the top" do
    expect(html).not_to include "badge"
    expect(html).not_to include "shields.io"
    expect(html).to start_with "<p>A gem that exists"
  end

  it "keeps an image that follows the first paragraph" do
    expect(html).to include %(<img src="https://raw.githubusercontent.com/dry-rb/fixture_gem/v1.0.0/docs/diagram.png" alt="Diagram">)
  end

  it "points relative links at GitHub at the built tag" do
    expect(html).to include %(<a href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/EXAMPLES.md">)
    expect(html).to include %(<a href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/CHANGELOG.md">)
  end

  it "leaves absolute URLs and same-page anchors alone" do
    expect(html).to include %(<a href="https://example.org">)
    expect(html).to include %(<a href="#usage">)
  end

  it "leaves code samples alone, braces and quotes included, and colors them" do
    code = html[%r{<pre class="syntax-highlighting">.*?</pre>}m]
    expect(code).to include %(<span class="source ruby">)
    expect(code.gsub(/<[^>]+>/, "")).to include "{ |w| w.render(io: $stdout) }"
    expect(code).to include "href=&quot;not-a-link&quot;"
  end

  it "leaves a code block that names no language uncolored" do
    expect(readme.html("```\n$ gem install x\n```\n")).to include %(<pre class="syntax-highlighting"><code><span class="text plain">$ gem install x)
  end

  context "when the README sits in a monorepo subdirectory" do
    let(:dir) { "core" }

    it "resolves relative links from that directory, and root links from the repo root" do
      expect(html).to include %(href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/core/EXAMPLES.md")
      expect(html).to include %(src="https://raw.githubusercontent.com/dry-rb/fixture_gem/v1.0.0/core/docs/diagram.png")
      expect(html).to include %(href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/CHANGELOG.md")
    end

    it "resolves ../ segments" do
      expect(readme.html("[up](../LICENSE)")).to include %(href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/LICENSE")
    end
  end

  it "keeps a later H1 and a centered logo block that is not at the top" do
    html = readme.html("Intro.\n\n# Later title\n")
    expect(html).to include "<h1"
  end

  it "drops a leading centered HTML block of images" do
    html = readme.html(%(<p align="center"><img src="logo.png"></p>\n\nHello.\n))
    expect(html.strip).to eq "<p>Hello.</p>"
  end

  describe "badges further down" do
    let(:markdown) do
      <<~MD
        Intro.

        ## Status

        [![Gem Version](https://badge.fury.io/rb/hanami.svg)](https://badge.fury.io/rb/hanami)
        [![CI](https://github.com/hanami/hanami/actions/workflows/ci.yml/badge.svg)](https://github.com/hanami/hanami/actions)
        [![Inline Docs](http://inch-ci.org/github/hanami/mailer.svg)](http://inch-ci.org/github/hanami/mailer)

        ## Installation

        ![Diagram](http://example.org/diagram.png)

        ### Status

        Stable, with a badge: [![CI](https://github.com/hanami/hanami/actions/workflows/ci.yml/badge.svg)](https://example.org)

        ## Contact
      MD
    end
    let(:html) { readme.html(markdown) }

    it "drops a paragraph of nothing but badges, anywhere" do
      expect(html).not_to include "badge.fury.io"
      expect(html).not_to include "inch-ci.org"
    end

    it "drops the Status heading that is left empty, and keeps one with content" do
      expect(html).not_to include %(<h2 id="status">)
      expect(html).to include %(<h3 id="status">Status</h3>)
      expect(html).to include "Stable, with a badge"
      expect(html).to include %(<h2 id="installation">Installation</h2>)
    end

    it "keeps a paragraph of images that are not badges, and loads an http:// image over https://" do
      expect(html).to include %(<img src="https://example.org/diagram.png" alt="Diagram">)
      expect(html).not_to include %(src="http:)
    end

    it "drops an empty Status heading at the end" do
      expect(readme.html("Intro.\n\n## Status\n\n[![CI](https://img.shields.io/x.svg)](https://x.org)\n").strip).to eq "<p>Intro.</p>"
    end
  end

  it "resolves single-quoted attributes too" do
    expect(readme.html(%(<p>See <a href='EXAMPLES.md'>examples</a>.</p>))).to include %(href='https://github.com/dry-rb/fixture_gem/blob/v1.0.0/EXAMPLES.md')
  end

  describe "#headings" do
    def headings(markdown) = readme.headings(readme.html(markdown)).map { [it.text, it.anchor, it.children.map { |child| [child.text, child.anchor] }] }

    it "lists the README's headings, with their ids" do
      expect(readme.headings(html).map { [it.text, it.anchor] }).to eq [["Usage", "usage"]]
    end

    it "nests the next level under each heading of the highest level, and leaves deeper ones out" do
      markdown = "# Title\n\n## Install\n\n### With Bundler\n\n#### Deep\n\n### By hand\n\n## Use\n"
      expect(headings(markdown)).to eq [
        ["Install", "install", [["With Bundler", "with-bundler"], ["By hand", "by-hand"]]],
        ["Use", "use", []]
      ]
    end

    it "uses the heading's text, without its markup" do
      expect(headings("Intro\n\n## The `call` method & [more](x.md)\n").map(&:first)).to eq ["The call method & more"]
    end

    it "lists a heading of the next level before the first top heading at the top" do
      expect(headings("Intro\n\n### Early\n\n## Later\n").map(&:first)).to eq %w[Early Later]
    end

    it "has none for a README with no headings" do
      expect(readme.headings(readme.html("Just text.\n"))).to eq []
    end
  end

  it "is blank for a blank README" do
    expect(readme.html(nil)).to eq ""
    expect(readme.html("  \n")).to eq ""
  end
end
