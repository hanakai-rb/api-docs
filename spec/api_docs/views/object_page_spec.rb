# frozen_string_literal: true

RSpec.describe APIDocs::Views::ObjectPage do
  # Extract and render once. The examples only read the HTML strings.
  before(:context) do
    @library = FixtureGemHelpers.extract_fixture_gem
    versions = FixtureGemHelpers.version_map(@library)
    view = described_class.new
    @widget_html = view.call(library: @library, namespace: find("FixtureGem::Widget"), versions:, context: SiteKitHelpers.fixture_context).to_s
    @error_html = view.call(library: @library, namespace: find("FixtureGem::Error"), versions:, context: SiteKitHelpers.fixture_context).to_s
    @helpers_html = view.call(library: @library, namespace: find("FixtureGem::Helpers"), versions:, context: SiteKitHelpers.fixture_context).to_s
    @mixin_html = view.call(library: @library, namespace: find("FixtureGem::Helpers::Mixin"), versions:, context: SiteKitHelpers.fixture_context).to_s
  end

  def find(path) = @library.namespaces.find { it.path == path }

  let(:html) { @widget_html }

  describe "layout" do
    it "themes the page for the gem's family" do
      expect(html).to include %(<html lang="en" class="theme-dry)
    end

    it "titles the page after the namespace and gem" do
      expect(html).to include "<title>FixtureGem::Widget · fixture_gem &middot; Hanakai API</title>"
    end

    it "embeds the site kit's header, footer and head script" do
      expect(html).to include %(<header class="hk-test-header)
      expect(html).to include %(<footer class="hk-test-footer">)
      head = html[%r{<head>.*</head>}m]
      expect(head).to include %(localStorage.getItem("hk-color-scheme"))
    end

    it "keeps the kit's root-relative site links as they are" do
      expect(html).to include %(<a href="/learn" class="is-active">Learn</a>)
      expect(html).to include %(<a href="/blog">Blog</a>)
    end

    it "loads the assets from under the /api base path" do
      expect(html).to include %(<link rel="shortcut icon" href="/api/assets/logos/hanakai-0123456789ab.svg" type="image/svg+xml">)
      expect(html).to include %(<link rel="stylesheet" href="/api/assets/css/docs-0123456789ab.css">)
      expect(html).to include %(<script src="/api/assets/js/site-0123456789ab/app.js" type="module" async></script>)
      expect(html).to include %(<script src="/api/assets/js/docs-search-0123456789ab.js" defer></script>)
      expect(html).to include %(<img src="/api/assets/logos/dry-0123456789ab.svg")
    end

    it "describes the page with the docstring's first sentence, as plain text" do
      expect(html).to include %(<meta name="description" content="A widget that frobnicates.">)
    end

    it "describes an undocumented page with a plain line" do
      library = @library.with(namespaces: [find("FixtureGem::Widget").with(summary: nil)])
      undocumented = described_class.new.call(
        library:, namespace: library.namespaces.first,
        versions: FixtureGemHelpers.version_map(library), context: SiteKitHelpers.fixture_context
      ).to_s
      expect(undocumented).to include %(<meta name="description" content="API documentation for FixtureGem::Widget in fixture_gem 1.0.">)
    end

    it "names itself as the canonical page, by absolute URL, when it is the newest version" do
      expect(html).to include %(<link rel="canonical" href="https://hanakai.org/api/fixture_gem/1.0/fixturegem/widget">)
    end

    it "gives the site-wide search its index URL and the base path" do
      expect(html).to include %(data-index="/api/search-index.json")
      expect(html).to include %(data-base-path="/api")
    end

    it "links the site-wide search to the site's own search, and leaves out the site's search modal" do
      expect(html).to include %(<a id="hk-gsearch-guides" href="/learn?search=")
      expect(html).not_to include "data-defo-pagefind-search"
    end
  end

  describe "content" do
    it "titles the page as a site guide is titled, outside the content's prose" do
      expect(html).to include %(<header>\n          <h1 class="text-4xl font-extrabold mb-4 tracking-tighter wrap-anywhere">FixtureGem::Widget</h1>)
      expect(html.index("<h1")).to be < html.index(%(<div class="content">))
    end

    it "links the superclass when it has a page" do
      expect(html).to include %(&lt; <a href="/api/fixture_gem/1.0/fixturegem/error"><code>FixtureGem::Error</code></a>)
    end

    it "shows an unrendered superclass as plain text (gating)" do
      expect(@error_html).to include "&lt; StandardError"
      expect(@error_html).not_to include %(<a href="/api/fixture_gem/1.0/standarderror")
    end

    it "passes extracted docstring HTML through unescaped" do
      expect(html).to include %(<a href="/api/fixture_gem/1.0/fixturegem/registry"><code>FixtureGem::Registry</code></a>)
    end

    it "anchors methods by their hex-escaped ids and escapes signatures" do
      expect(html).to include %(<h3 id="5b5d3d-instance_method">)
      expect(html).to include %(<h3 id="build-class_method"><code>.build(size = nil) → FixtureGem::Widget</code></h3>)
    end

    it "lists mixins as links" do
      expect(html).to include %(<strong>Includes:</strong> <a href="/api/fixture_gem/1.0/fixturegem/helpers/mixin"><code>FixtureGem::Helpers::Mixin</code></a>)
    end

    it "renders parameter type lists" do
      expect(html).to include %(<code>size</code> (<code>Integer</code>, <code>nil</code>))
    end

    it "renders raise type lists without a leading space" do
      expect(html).to include %(<li>(<a href="/api/fixture_gem/1.0/fixturegem/error"><code>FixtureGem::Error</code></a>) — when the size is negative</li>)
    end

    it "links the namespace's source file on GitHub, in a new tab" do
      expect(html).to include %(&middot; <a href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/lib/fixture_gem/widget.rb#L7" target="_blank" rel="noopener" class="hk-source-link">lib/fixture_gem/widget.rb</a>)
    end

    it "links each method's source on GitHub, in a new tab" do
      expect(html).to include %(<a href="https://github.com/dry-rb/fixture_gem/blob/v1.0.0/lib/fixture_gem/widget.rb#L23" target="_blank" rel="noopener" class="hk-source-link">source</a>)
    end

    it "lists aliases as prefixed code" do
      expect(html).to include "Also known as: <code>#draw</code>"
    end

    it "renders examples as colored Ruby code blocks, as the site does" do
      example = html[%r{<pre class="syntax-highlighting"><code><span class="source ruby">widget.*?</code></pre>}m]
      expect(example).not_to be_nil
      expect(example.gsub(/<[^>]+>/, "")).to eq "widget[:knob] = Knob.new\n"
    end

    # The site guides' markup around a code block: its copy button, then the block.
    def framed(code_start)
      %r{<div class="pre-wrapper" data-defo-copy-code>\s*<button type="button" class="pre-wrapper__button" aria-label="Copy"><svg[^>]*pre-wrapper__icon--copy.*?</svg><svg[^>]*pre-wrapper__icon--check.*?</svg></button>\s*<pre class="syntax-highlighting"><code><span class="source ruby">#{code_start}}m
    end

    it "frames each code block with the site's copy button: examples, docstring code and constant values" do
      expect(html).to match framed(%(widget<span class="punctuation section array))
      expect(html).to match framed(%(widget<span class="punctuation accessor ruby">.</span>render))
      expect(html).to match framed(%(<span class="constant numeric))
      expect(html.scan(%(<div class="pre-wrapper" data-defo-copy-code>)).size).to eq html.scan("<pre").size
    end

    it "keeps the braces of a docstring's code block" do
      block = html[%r{<pre[^>]*>(?:(?!</pre>).)*?render(?:(?!</pre>).)*?</pre>}m]
      expect(CGI.unescapeHTML(block.gsub(/<[^>]+>/, ""))).to eq "widget.render(io: $stdout, **{force: true})\n"
    end
  end

  describe "versions" do
    it "shows a plain version pill and no banner when only one version is built" do
      expect(html).to include %(<div class="inline-flex gap-1 items-center bg-primary rounded-lg px-2 py-1 text-primary-reversed normal-case">v1.0</div>)
      expect(html).not_to include "version-banner"
    end

    context "with several versions built" do
      before(:context) do
        # 1.1 has every fixture page except FixtureGem::Error.
        newest = FixtureGemHelpers.extract_fixture_gem(label: "1.1")
        newest = newest.with(namespaces: newest.namespaces.reject { it.path == "FixtureGem::Error" })
        oldest = FixtureGemHelpers.extract_fixture_gem(label: "0.9")
        versions = FixtureGemHelpers.version_map(oldest, @library, newest)

        view = described_class.new
        render = ->(library, path) {
          view.call(library:, namespace: library.namespaces.find { it.path == path }, versions:, context: SiteKitHelpers.fixture_context).to_s
        }
        @old_widget_html = render.call(@library, "FixtureGem::Widget")
        @old_error_html = render.call(@library, "FixtureGem::Error")
        @new_widget_html = render.call(newest, "FixtureGem::Widget")
      end

      it "lists the versions newest first, each linking to the same page" do
        links = @old_widget_html.scan(%r{href="(/api/fixture_gem/[^"]+)">v([\d.]+)}).map(&:reverse)
        expect(links).to eq [
          ["1.1", "/api/fixture_gem/1.1/fixturegem/widget"],
          ["1.0", "/api/fixture_gem/1.0/fixturegem/widget"],
          ["0.9", "/api/fixture_gem/0.9/fixturegem/widget"]
        ]
      end

      it "links a version that lacks the page to its entry page, the overview" do
        expect(@old_error_html).to include %(href="/api/fixture_gem/1.1">v1.1)
        expect(@old_error_html).to include %(href="/api/fixture_gem/0.9/fixturegem/error">v0.9)
      end

      it "marks the current version in the picker" do
        expect(@old_widget_html).to match %r{bg-primary-reversed text-primary[^"]*" href="/api/fixture_gem/1\.0/fixturegem/widget">v1\.0<svg}
      end

      it "shows a banner on an older version, linking to the same page in the newest" do
        banner = @old_widget_html[/<div[^>]*data-testid="version-banner".*?<\/div>\s*<\/div>/m]
        expect(banner).to include "You’re viewing the API docs for version 1.0."
        expect(banner).to include %(<a class="text-rom-500 dark:text-rom-400" href="/api/fixture_gem/1.1/fixturegem/widget">View latest -&gt;</a>)
      end

      it "points the banner at the newest version's entry page when the page is gone" do
        expect(@old_error_html).to include %(href="/api/fixture_gem/1.1">View latest -&gt;</a>)
      end

      it "shows no banner on the newest version" do
        expect(@new_widget_html).not_to include "version-banner"
      end

      it "names the same page in the newest version as canonical on an older version" do
        expect(@old_widget_html).to include %(<link rel="canonical" href="https://hanakai.org/api/fixture_gem/1.1/fixturegem/widget">)
      end

      it "names itself as canonical when the newest version lacks the page" do
        expect(@old_error_html).to include %(<link rel="canonical" href="https://hanakai.org/api/fixture_gem/1.0/fixturegem/error">)
      end
    end
  end

  describe "breadcrumbs" do
    def crumbs(page_html) = page_html[%r{<nav aria-label="Breadcrumb".*?</nav>}m]

    it "shows API and the gem, each a link, with an arrow between them" do
      [html, @mixin_html].each do |page_html|
        row = crumbs(page_html)
        expect(row.scan(/<a [^>]*>[^<]*<\/a>/)).to eq [
          %(<a class="hover:underline" href="/api">API</a>),
          %(<a class="hover:underline" href="/api/fixture_gem/1.0">fixture_gem</a>)
        ]
        expect(row.scan(%(class="fill-current -mt-0.5" height="16" viewBox="0 0 256 256" width="16"><path d="M224.49)).size).to eq 1
      end
    end

    it "ends with the version picker, and the family's logo on small screens, as the site's row does" do
      row = crumbs(html)
      expect(row).to match %r{<div class="flex gap-2 order-2 sticky top-3 self-start items-center">\s*<div class="relative font-mono text-xs" data-testid="version-select">.*>v1\.0<}m
      expect(row).to include %(<img src="/api/assets/logos/dry-0123456789ab.svg" alt="" width="28" height="28" class="lg:hidden">)
      expect(html.scan(%(data-testid="version-select")).size).to eq 1
    end

    it "sits above the content, outside it" do
      expect(html.index(%(aria-label="Breadcrumb"))).to be < html.index(%(<div class="content">))
    end
  end

  describe "On this page" do
    def toc(page_html) = page_html[%r{data-testid="toc".*?</nav>}m]

    # [depth, text, anchor] for each entry, in order.
    def entries(page_html) = toc(page_html).to_s.scan(/data-depth="(\d)" href="#([^"]+)">([^<]+)</).map { |depth, anchor, text| [depth.to_i, CGI.unescapeHTML(text), anchor] }

    it "lists the See also block, then the sections, with each constant and method under its own" do
      expect(entries(html)).to eq [
        [0, "See also", "see-also"],
        [0, "Constants", "constants"],
        [1, "DEFAULT_SIZE", "DEFAULT_SIZE"],
        [0, "Class methods", "class-methods"],
        [1, ".build", "build-class_method"],
        [0, "Instance methods", "instance-methods"],
        [1, "#[]=", "5b5d3d-instance_method"],
        [1, "#draw", "draw-instance_method"],
        [1, "#render", "render-instance_method"]
      ]
    end

    it "lists the namespace's children's section" do
      expect(entries(@helpers_html).first).to eq [0, "Defined under namespace", "defined-under-namespace"]
    end

    it "links each entry to a heading in the page's content, where toc-scroll looks for it" do
      [html, @helpers_html, @error_html].each do |page_html|
        content = page_html[%r{<div id="page-content">.*}m]
        entries(page_html).each { |_, _, anchor| expect(content).to include %(id="#{anchor}") }
      end
    end

    it "runs on the site's toc-scroll view, on large screens, over the scrolling column" do
      expect(toc(html)).to include %(data-defo-toc-scroll="{&quot;anchorContainerSelector&quot;:&quot;#page-content&quot;,&quot;scrollReferenceSelector&quot;:&quot;#toc-scrolling-panel&quot;,&quot;breakpoints&quot;:[&quot;lg&quot;]}")
      expect(html).to include %(<div id="toc-scrolling-panel" class="hidden lg:block flex-1 overflow-y-auto scrolling-panel)
      expect(html).to include %(<div class="toc-indicator)
    end

    it "puts the column on the right of the content, in the site's guide grid" do
      expect(html).to include %(<section class="lg:col-span-13 lg:grid lg:grid-cols-13 min-w-0">)
      expect(html).to include %(<aside class="lg:col-span-3 lg:order-2)
      expect(html).to include %(<div class="lg:col-span-10 lg:pr-8 lg:mt-7 lg:mb-14 min-w-0">)
    end

    describe "on small screens" do
      def mobile_toc(page_html) = page_html[%r{<div id="mpn-toc-container".*?</nav>}m]

      it "drops down from the mobile page nav, beside the gem's page list, with the same entries" do
        expect(html).to include %(<button id="mpn-toc-button")
        expect(html).to include %(&quot;tocButtonSelector&quot;:&quot;#mpn-toc-button&quot;,&quot;tocContainerSelector&quot;:&quot;#mpn-toc-container&quot;)
        expect(mobile_toc(html).scan(/href="(#[^"]+)"/).flatten).to eq toc(html).scan(/href="(#[^"]+)"/).flatten
      end

      it "marks the entry for the URL's hash with the site's target-current view" do
        expect(mobile_toc(html)).to include %(data-defo-target-current='{"activeClassNames":["font-bold","b-primary"]}')
      end

      it "names the gem, not its version, on the page list's button" do
        button = html[%r{<button id="mpn-nav-button".*?</button>}m]
        expect(button).to include "fixture_gem"
        expect(button).not_to include "1.0"
      end

      it "has no On this page dropdown on a page with no sections" do
        expect(@error_html).not_to include %(id="mpn-toc-button")
        expect(@error_html).not_to include %(id="mpn-toc-container")
      end
    end

    it "has no column on a page with no sections" do
      expect(@error_html).not_to include "toc-scrolling-panel"
    end
  end

  describe "See also" do
    def see_also(page_html) = page_html[%r{<aside[^>]*data-testid="see-also".*?</aside>}m]

    it "lists the guide pages that name the class, with the guide's name when it is not the title" do
      block = see_also(html)
      expect(block).to match %r{href="/learn/dry/fixture_gem/v1\.1/widgets"\s*>\s*Widgets\s*</a>}
      expect(block).to include %(<span class="text-sm text-neutral-subtle">in the Fixture Gem guide</span>)
    end

    it "sits under the description, above the sections, outside the prose" do
      expect(html.index("A widget that frobnicates.")).to be < html.index(%(data-testid="see-also"))
      expect(html.index(%(data-testid="see-also"))).to be < html.index(%(<h2 id="constants">))
      expect(html).to match %r{</div>\s*<aside\s+class="\s+my-8 rounded-lg}
    end

    it "is left out on a page that no guide names" do
      expect(@error_html).not_to include %(data-testid="see-also")
      expect(@helpers_html).not_to include %(data-testid="see-also")
    end

    it "is in the mobile On this page dropdown too" do
      mobile_toc = html[%r{<div id="mpn-toc-container".*?</nav>}m]
      expect(mobile_toc).to include %(href="#see-also">See also</a>)
    end
  end

  describe "sidebar" do
    it "carries the docs-search.js contract: ids, data attributes, chips" do
      expect(html).to include %(<div id="hk-search" data-index="/api/fixture_gem/1.0/search-index.json")
      expect(html).to include %(id="hk-search-input")
      expect(html).to include %(id="hk-search-chips")
      expect(html).to include %(id="hk-search-results")
      expect(html).to include %(<template id="hk-result-tpl">)
      expect(html).to include %(id="hk-tree")
      expect(html).to include %(data-kind="all" aria-pressed="true")
      expect(html).to include "<span data-title"
      expect(html).to include "<span data-context"
    end

    it "highlights the current page in the nested tree" do
      expect(html).to match %r{font-bold text-primary[^>]*href="/api/fixture_gem/1\.0/fixturegem/widget">Widget<}
      expect(html).to match %r{text-link[^>]*href="/api/fixture_gem/1\.0/fixturegem/registry">Registry<}
    end

    it "shows the sidebar on large screens and the mobile page nav on small ones" do
      expect(html).to include %(<div class="hidden lg:block lg:max-h-)
      expect(html).to include %(<div class="lg:hidden -mx-4" data-defo-mobile-page-nav=)
      expect(html).to include %(id="mpn-nav-button")
      expect(html).to include %(id="mpn-nav-container")
    end

    it "scrolls the current page's row into view on load, with the site's view, as a guide does" do
      expect(html).to include %(scrolling-panel pr-2" data-defo-ensure-active-nav-link-visible='{"id":"desktop-pages-nav"}'>)
    end

    it "renders the page tree in both, highlighting the current page" do
      expect(html.scan(%r{font-bold text-primary[^>]*href="/api/fixture_gem/1\.0/fixturegem/widget">Widget<}).size).to eq 2
    end

    it "links the overview page, not highlighted" do
      expect(html).to match %r{text-link[^>]*href="/api/fixture_gem/1\.0">Overview<}
    end

    it "renders a page-less container as a non-clickable heading" do
      expect(html).to match %r{<span[^>]*text-neutral-subtle[^>]*>FixtureGem</span>}
    end

    it "indents nested nodes by depth" do
      expect(html).to include %(style="padding-left: 0.75rem")
    end
  end
end
