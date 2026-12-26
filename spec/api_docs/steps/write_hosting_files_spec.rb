# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::WriteHostingFiles do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = Pathname(dir)
      expect { described_class.new(publish_dir: dir, origin: "https://hanakai.org").call }.to output(/_headers/).to_stdout
      example.run
    end
  end

  let(:headers) { @dir.join("_headers").read }

  # path => Cache-Control, from Netlify's format: a path, then indented headers.
  def rules
    headers.lines.reject { it.start_with?("#") || it.strip.empty? }.each_slice(2).to_h { |path, header|
      [path.strip, header.strip.delete_prefix("Cache-Control: ")]
    }
  end

  it "caches the hashed assets for ever, and the fonts, whose names stay, for a week" do
    expect(rules).to eq(
      "/api/assets/css/*" => "public, max-age=31536000, immutable",
      "/api/assets/js/*" => "public, max-age=31536000, immutable",
      "/api/assets/logos/*" => "public, max-age=31536000, immutable",
      "/api/assets/fonts/*" => "public, max-age=604800"
    )
  end

  it "has no rule that matches the pages or the search indexes, so they keep Netlify's short default" do
    expect(rules.keys).to all(start_with("/api/assets/"))
  end

  it "keeps crawlers off the docs site's own domain" do
    robots = @dir.join("robots.txt").read
    expect(robots).to include "User-agent: *\nDisallow: /\n"
    expect(robots).to include "https://hanakai.org/api"
  end
end
