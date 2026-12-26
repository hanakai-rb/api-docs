# frozen_string_literal: true

require "net/http"
require "tmpdir"

RSpec.describe APIDocs::PreviewServer do
  around do |example|
    Dir.mktmpdir do |tmp|
      @tmp = Pathname(tmp)
      @tmp.join("build/api").mkpath
      @tmp.join("build/api.html").write("docs landing")
      @tmp.join("build/api/dry-types").mkpath
      @tmp.join("build/api/dry-types/1.9.html").write("dry-types overview")
      @tmp.join("build/api/dry-types/1.9/dry").mkpath
      @tmp.join("build/api/dry-types/1.9/dry/types.html").write("Dry::Types")
      @tmp.join("site/learn").mkpath
      @tmp.join("site/learn.html").write("site learn")
      @tmp.join("site/learn/hanami.html").write("hanami guides")
      example.run
    end
  end

  # Starts the server on a free port, yields, then stops it.
  def serving(**options)
    server = described_class.new(dir: @tmp.join("build"), port: 0, quiet: true, **options)
    @base = server.url.delete_suffix("/api")
    thread = Thread.new { server.call }
    yield
  ensure
    server&.stop
    thread&.join
  end

  def get(path) = Net::HTTP.get_response(URI("#{@base}#{path}"))

  it "serves the docs at /api, with their pages at their URLs with or without .html" do
    serving do
      expect(get("/api").body).to eq "docs landing"
      expect(get("/api/").body).to eq "docs landing"
      expect(get("/api/dry-types/1.9").body).to eq "dry-types overview"
      expect(get("/api/dry-types/1.9/dry/types").body).to eq "Dry::Types"
      expect(get("/api/dry-types/1.9/dry/types.html").body).to eq "Dry::Types"
      expect(get("/learn").code).to eq "404"
    end
  end

  it "serves a site build at /, with its pages at their URLs without .html, and the docs at /api" do
    serving(site_dir: @tmp.join("site")) do
      expect(get("/api").body).to eq "docs landing"
      expect(get("/api/dry-types/1.9").body).to eq "dry-types overview"
      expect(get("/learn").body).to eq "site learn"
      expect(get("/learn?search=router").body).to eq "site learn"
      expect(get("/learn/hanami").body).to eq "hanami guides"
    end
  end

  it "says so when there is no build" do
    expect { described_class.new(dir: @tmp.join("nowhere"), port: 0, quiet: true).url }.to raise_error(ArgumentError, /rake build/)
  end
end
