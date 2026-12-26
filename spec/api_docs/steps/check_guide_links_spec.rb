# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::CheckGuideLinks do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = Pathname(dir)
      example.run
    end
  end

  def file(path, content = "")
    @dir.join(path).tap { it.dirname.mkpath }.write(content)
  end

  # hanami-view builds 3.1 and 3.0 (2.2 redirects to 3.0); dry-operation builds 1.2.
  before do
    file("api/hanami-view/3.1.html")
    file("api/hanami-view/3.1/hanami/view/part.html")
    file("api/hanami-view/3.0.html")
    file("api/dry-operation/1.2.html")
    file("_redirects", <<~REDIRECTS)
      /api/hanami-view/latest  /api/hanami-view/3.1  302
      /api/hanami-view/latest/*  /api/hanami-view/3.1/:splat  302
      /api/hanami-view/2.2  /api/hanami-view/3.0  302
      /api/hanami-view/2.2/*  /api/hanami-view/3.0/:splat  302
      /api/dry-operation/latest  /api/dry-operation/1.2  302
      /api/dry-operation/latest/*  /api/dry-operation/1.2/:splat  302
    REDIRECTS
  end

  def item(gem, class_path, url, version: "3.1", api_version: version, family: "hanami")
    {"gem" => gem, "class_path" => class_path, "title" => "T", "guide" => "G", "url" => url,
     "family" => family, "version" => version, "newest" => version == "3.1", "api_version" => api_version}
  end

  let(:manifest) { APIDocs::Manifest.new("hanami-view" => {}, "dry-operation" => {}) }

  def check(see_also: [], text_links: [])
    described_class.new(
      guide_links: APIDocs::GuideLinks.new(see_also:, text_links:, gem_guides: []),
      catalog_gems: %w[hanami-view dry-operation hanami-router],
      manifest:,
      link_check: APIDocs::LinkCheck.new(publish_dir: @dir)
    ).call
  end

  it "says so when every reference has a page, also by redirect" do
    see_also = [
      item("hanami-view", "Hanami::View::Part", "/learn/hanami/v3.1/views/parts"),
      item("hanami-view", nil, "/learn/hanami/v2.2/views", version: "2.2"),
      item("dry-operation", nil, "/learn/hanami/v3.0/operations", version: "3.0", api_version: "latest")
    ]
    expect { check(see_also:) }.to output(/✓ guide links \(3 references from the site's guides, none dead\)/).to_stdout
  end

  it "warns about each dead reference, with the guide page that holds it, and does not fail" do
    see_also = [
      item("hanami-view", "Hanami::View::Part", "/learn/hanami/v3.0/views/parts", version: "3.0"),
      item("hanami-view", "Hanami::View::Typo", "/learn/hanami/v3.1/views")
    ]
    text_links = [
      item("hanami-vew", nil, "/learn/hanami/v3.1/views/parts"),
      item("hanami-view", nil, "/learn/hanami/v3.2/views", version: "3.2")
    ]

    expect { check(see_also:, text_links:) }.to output(
      a_string_including(
        "  ! /learn/hanami/v3.0/views/parts: hanami-view#Hanami::View::Part: no page at /api/hanami-view/3.0/hanami/view/part",
        "  ! /learn/hanami/v3.1/views: hanami-view#Hanami::View::Typo: no page at /api/hanami-view/3.1/hanami/view/typo",
        "  ! /learn/hanami/v3.1/views/parts: hanami-vew: the API docs have no gem hanami-vew",
        "  ! /learn/hanami/v3.2/views: hanami-view: no page at /api/hanami-view/3.2",
        "! guide links: 4 of 4 references from the site's guides are dead. This is only a warning: fix them in the site's guides."
      )
    ).to_stderr
  end

  it "counts a reference once when a page has it as a see_also item and in its text" do
    reference = item("hanami-view", "Hanami::View::Part", "/learn/hanami/v3.1/views/parts")
    expect { check(see_also: [reference], text_links: [reference]) }.to output(/1 references/).to_stdout
  end

  it "does not check the references to a gem that this build did not render" do
    see_also = [item("hanami-router", "Hanami::Router", "/learn/hanami/v3.1/routing")]
    expect { check(see_also:) }.to output(/0 references .* none dead; 1 not checked, as their gems are not in this build/).to_stdout
  end
end
