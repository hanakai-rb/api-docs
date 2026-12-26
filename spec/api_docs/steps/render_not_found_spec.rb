# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::RenderNotFound do
  it "writes 404.html at the publish root, in the site layout, with no canonical URL" do
    Dir.mktmpdir do |dir|
      step = described_class.new(publish_dir: dir, context: SiteKitHelpers.fixture_context)
      expect { step.call }.to output(/404 page/).to_stdout

      html = File.read(File.join(dir, "404.html"))
      expect(html).to include "<title>Page not found &middot; Hanakai API</title>"
      expect(html).to include %(<header class="hk-test-header)
      expect(html).to include %(<a href="/api">)
      expect(html).to include %(href="/api/assets/css/docs-0123456789ab.css")
      expect(html).not_to include %(rel="canonical")
    end
  end
end
