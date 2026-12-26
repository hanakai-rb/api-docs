# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::LinkCheck do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = Pathname(dir)
      example.run
    end
  end

  def file(path, content = "")
    @dir.join(path).tap { it.dirname.mkpath }.write(content)
  end

  def page(path, *urls)
    file(path, urls.map { %(<a href="#{it}">x</a>) }.join("\n"))
  end

  def dead = described_class.new(publish_dir: @dir).call.map { [it.page, it.url] }

  before do
    file("api.html")
    file("api/dry-cli/2.0.html")
    file("api/dry-cli/2.0/dry/cli.html")
    file("api/assets/css/docs-0123456789ab.css")
    file("_redirects", <<~REDIRECTS)
      /  /api  302
      /api/dry-cli  /api/dry-cli/2.0  302
      /api/dry-cli/latest  /api/dry-cli/2.0  302
      /api/dry-cli/latest/*  /api/dry-cli/2.0/:splat  302
      /api/dry-cli/1.3  /api/dry-cli/2.0  302
      /api/dry-cli/1.3/*  /api/dry-cli/2.0/:splat  302
    REDIRECTS
  end

  it "passes links to files, to pages without .html, and with query strings or anchors" do
    page "api/dry-cli/2.0/dry/other.html",
      "/api/dry-cli/2.0/dry/cli#call-instance_method", "/api", "/api/dry-cli/2.0", "/api/dry-cli/2.0/dry/cli.html",
      "cli", "../../2.0/dry/cli?x=1", "/api/assets/css/docs-0123456789ab.css"
    expect(dead).to eq []
  end

  it "reports links with a trailing slash, which redirect instead of serving the page" do
    page "api.html", "/api/", "/api/dry-cli/2.0/"
    expect(dead).to eq [["/api.html", "/api/"], ["/api.html", "/api/dry-cli/2.0/"]]
  end

  it "passes links that a _redirects rule sends to a file, exact or by splat" do
    page "api.html", "/api/dry-cli", "/api/dry-cli/latest", "/api/dry-cli/latest/dry/cli", "/api/dry-cli/1.3/dry/cli"
    expect(dead).to eq []
  end

  it "reports links with no file, and redirects to no file" do
    page "api.html", "/api/dry-cli/2.0/dry/gone", "/api/dry-cli/latest/dry/gone", "/api/dry-monads"
    expect(dead).to eq [
      ["/api.html", "/api/dry-cli/2.0/dry/gone"],
      ["/api.html", "/api/dry-cli/latest/dry/gone"],
      ["/api.html", "/api/dry-monads"]
    ]
  end

  it "checks src as well as href, in single or double quotes, and decodes entities" do
    file("api/a.html", %(<script src="/api/assets/js/nope.js"></script><img src='/api/nope.svg'><a href="/api/dry-cli/2.0/dry/cli?a=1&amp;b=2">x</a>))
    expect(dead).to eq [["/api/a.html", "/api/assets/js/nope.js"], ["/api/a.html", "/api/nope.svg"]]
  end

  it "leaves alone external links, anchors, and the main site's links outside the base path" do
    page "api.html", "https://github.com/dry-rb", "//cdn.example/x.js", "mailto:x@example.com", "#top", "/learn", "/blog/"
    expect(dead).to eq []
  end

  it "checks the 404 page at the publish root too" do
    page "404.html", "/api", "/api/missing"
    expect(dead).to eq [["/404.html", "/api/missing"]]
  end

  it "leaves alone the root-relative links to the site's guides, which leave the docs" do
    page "api/dry-cli/2.0.html", "/learn/dry/dry-cli/v2.0", "/learn/hanami/v3.1/views/parts"
    expect(dead).to eq []
  end

  describe "#page?" do
    let(:check) { described_class.new(publish_dir: @dir) }

    it "is true for a URL with a page, directly or by redirects" do
      expect(check.page?("/api/dry-cli/2.0/dry/cli")).to be true
      expect(check.page?("/api/dry-cli/latest/dry/cli")).to be true
      expect(check.page?("/api/dry-cli/1.3")).to be true
    end

    it "is false for a URL with no page, or a redirect to none" do
      expect(check.page?("/api/dry-cli/2.0/dry/gone")).to be false
      expect(check.page?("/api/dry-cli/1.3/dry/gone")).to be false
      expect(check.page?("/api/dry-cli/0.9")).to be false
    end
  end

  it "does not treat text in code as a link" do
    file("api/a.html", %(<pre><code>link_to "x", href=&quot;/api/nope&quot;</code></pre>))
    expect(dead).to eq []
  end
end
