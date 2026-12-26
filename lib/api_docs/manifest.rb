# frozen_string_literal: true

require "fileutils"
require "json"

module APIDocs
  # The record of what the render step produced: each rendered gem/version, its entry page and all
  # its pages, persisted to tmp/manifest.json as
  #
  #   { gem => { minor => { "entry_url" => url, "page_urls" => [url, …] } } }
  #
  # so the landing page, the redirects and the sitemap (later steps) can point at each gem's pages.
  # A gem's entry page is its overview page (see Library#overview_url); a gem missing here failed to
  # render.
  class Manifest
    DEFAULT_PATH = APIDocs.root.join("tmp/manifest.json")

    # Load the manifest that the render step wrote.
    def self.load(path: DEFAULT_PATH)
      new(JSON.parse(File.read(path)))
    rescue Errno::ENOENT
      abort "#{path} missing — run `rake build` first"
    end

    def initialize(data = {})
      @data = data
    end

    # @param library [Doc::Library] the rendered gem version
    def record(library)
      (@data[library.gem_name] ||= {})[library.version] = {
        "entry_url" => library.overview_url,
        "page_urls" => [library.overview_url, *library.namespaces.map(&:url)]
      }
    end

    def write(path: DEFAULT_PATH)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, JSON.pretty_generate(@data))
    end

    # The names of the gems that rendered.
    def gem_names = @data.keys

    # The page /<gem> and the landing row point at; nil when the gem version was not rendered.
    def entry_url(gem_name, version_label)
      @data.dig(gem_name, version_label, "entry_url")
    end

    # Every page of the gem version, the overview first; [] when the gem version was not rendered.
    def page_urls(gem_name, version_label)
      @data.dig(gem_name, version_label, "page_urls") || []
    end
  end
end
