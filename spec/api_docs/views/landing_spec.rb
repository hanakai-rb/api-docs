# frozen_string_literal: true

RSpec.describe APIDocs::Views::Landing do
  subject(:html) { described_class.new.call(families:, context: SiteKitHelpers.fixture_context).to_s }

  let(:families) do
    [
      APIDocs::Doc::FamilySection.new(
        slug: "dry",
        name: "Dry",
        tagline: "Nice & tidy",
        gems: [
          APIDocs::Doc::GemRow.new(
            name: "dry-types",
            href: "/dry-types/1.9/Dry/Types.html",
            documented: true,
            version_label: "1.9",
            description: %(Type <system> & "coercion")
          ),
          APIDocs::Doc::GemRow.new(
            name: "dry-secret",
            href: "https://github.com/dry-rb/dry-secret",
            documented: false,
            version_label: "1.0",
            description: nil
          )
        ]
      )
    ]
  end

  it "wraps the page in the hanakai-themed layout" do
    expect(html).to include %(<html lang="en" class="theme-hanakai)
    expect(html).to include "<title>API documentation &middot; Hanakai API</title>"
  end

  it "has no breadcrumb row" do
    expect(html).not_to include %(aria-label="Breadcrumb")
  end

  it "describes the page and names itself as canonical, on the configured origin" do
    expect(html).to include %(<meta name="description" content="API documentation for the Ruby gems of Hanami, Dry and Rom.">)
    expect(html).to include %(<link rel="canonical" href="https://hanakai.org/api">)

    context = APIDocs::Views::Context.new(kit: SiteKitHelpers.fixture_kit, assets: SiteKitHelpers.fixture_assets, origin: "https://staging.example")
    expect(described_class.new.call(families:, context:).to_s).to include %(<link rel="canonical" href="https://staging.example/api">)
  end

  it "renders a themed section per family" do
    expect(html).to include %(<section id="dry" class="theme-dry)
    expect(html).to include ">Dry</h2>"
    expect(html).to include "Nice &amp; tidy"
  end

  it "puts the family's animated logo inline, in the heading that plays it" do
    expect(html).to include %(<div class="hk-project-heading)
    expect(html).to include %(<svg class="anim-logo anim-logo--orange)
    expect(html).not_to include %(<img src="/api/assets/logos/dry-0123456789ab.svg")
  end

  it "shows the static logo when the kit has no animated logo for the family" do
    hanami = families.first.with(slug: "hanami", name: "Hanami")
    html = described_class.new.call(families: [hanami], context: SiteKitHelpers.fixture_context).to_s

    expect(html).to include %(<img src="/api/assets/logos/hanami-0123456789ab.svg")
    expect(html).not_to include "anim-logo--"
  end

  it "links documented gems to their entry page with a version label" do
    expect(html).to include %(href="/dry-types/1.9/Dry/Types.html")
    expect(html).to include ">1.9</span>"
  end

  it "links undocumented gems to their source in a new tab" do
    expect(html).to include %(href="https://github.com/dry-rb/dry-secret" target="_blank" rel="noopener")
    expect(html).to include %(<span class="sr-only">Source on GitHub</span>)
  end

  it "escapes gemspec-sourced descriptions" do
    expect(html).to include "Type &lt;system&gt; &amp; &quot;coercion&quot;"
    expect(html).not_to include "<system>"
  end
end
