# frozen_string_literal: true

require "json"

module APIDocs
  # Where the site's guides link to the API docs, from the kit's `guides.json` (its format is in the
  # "Site kit" section of the site's README), so that the docs can link back to the guides and check
  # the guides' references.
  #
  # The site links each reference at a docs version, and the kit says which (`api_version`: a minor
  # such as "3.1", or "latest", the newest version we build). The site's own link code sets it, so
  # the docs do not repeat the site's rule.
  #
  # Which guides a page shows (`#for_page`), for a gem version and a page (the overview, or a class
  # or module):
  #
  # 1. The entries that name the page: `see_also` entries for the gem and class path (none for the
  #    overview). The overview also has the gem's own guide (`gem_guides`), first.
  # 2. An entry linked at a minor shows on the version with that minor. When no entry is linked at
  #    this version's minor, the ones from the newest guide versions show instead: a page of
  #    hanami-view 3.0 that only the Hanami 3.1 guides name links to those, and dry-types 1.9 (the
  #    site has guides for 1.7 and 1.8) links to its 1.8 guide.
  # 3. An entry linked at `latest` (a gem from another family's guide, such as dry-operation from
  #    the Hanami "Operations" guide) shows only on the gem's newest version, and only from the
  #    newest guide version: that is where its link goes.
  # 4. No guide page shows twice.
  class GuideLinks
    Malformed = Class.new(StandardError)

    # The keys of each `see_also` and `text_links` entry.
    ENTRY_KEYS = %w[gem class_path title guide url family version newest api_version].freeze

    # The keys whose values are always text (the others can be null).
    TEXT_KEYS = %w[gem title guide url family api_version].freeze

    # The keys of each version of a `gem_guides` guide.
    GEM_GUIDE_VERSION_KEYS = %w[version url newest api_version].freeze

    # The `api_version` of a link to the newest version that we build.
    LATEST = "latest"

    # One guide or guide page that names a gem, or a gem and a class path. `api_version` is the docs
    # version that the site links it at: a minor ("3.1"), or LATEST.
    Entry = Data.define(:gem, :class_path, :title, :guide, :url, :family, :version, :newest, :api_version) do
      # Does the site link it at one minor (not LATEST)?
      def pinned? = api_version != LATEST

      # The docs page that the guide links to: "/api/hanami-view/3.1/hanami/view/part".
      def api_url
        urls = Urls.for_version(gem, api_version)
        class_path ? urls.page_url(class_path) : urls.overview_url
      end

      def reference = [gem, class_path].compact.join("#")

      def to_link = Doc::GuideLink.new(title:, guide:, url:)
    end

    # No guides: an older kit, with no `guides.json`.
    def self.none = new(see_also: [], text_links: [], gem_guides: [])

    # @param json [String] the content of `guides.json`
    # @raise [Malformed] when it is not the shape that the contract gives
    def self.parse(json)
      data = JSON.parse(json)
      raise Malformed, "guides.json: expected an object, got #{data.class}" unless data.is_a?(Hash)

      new(**%w[see_also text_links gem_guides].to_h { [it.to_sym, list(data, it)] })
    rescue JSON::ParserError => e
      raise Malformed, "guides.json is not JSON: #{e.message.lines.first.strip}"
    end

    def self.list(data, key)
      value = data.fetch(key) { raise Malformed, %(guides.json has no "#{key}") }
      raise Malformed, %(guides.json: "#{key}" is not a list) unless value.is_a?(Array)

      value.each_with_index do |item, index|
        raise Malformed, %(guides.json: #{key}[#{index}] is not an object) unless item.is_a?(Hash)
      end
    end
    private_class_method :list

    # @param see_also, text_links, gem_guides [Array<Hash>] as in guides.json
    def initialize(see_also:, text_links:, gem_guides:)
      @own_guides = gem_guides.each_with_index.flat_map { |guide, index| own_guide_entries(guide, index) }
      @see_also = see_also.each_with_index.map { |item, index| entry(item, "see_also[#{index}]") }
      @text_links = text_links.each_with_index.map { |item, index| entry(item, "text_links[#{index}]") }
    end

    # The guides to show on one page.
    #
    # @param gem_name [String]
    # @param version [String] the page's version label ("3.1")
    # @param newest [Boolean] is it the gem's newest built version?
    # @param class_path [String, nil] the page's namespace; nil for the overview
    # @return [Array<Doc::GuideLink>]
    def for_page(gem_name:, version:, newest:, class_path: nil)
      named = @see_also.select { it.gem == gem_name && it.class_path == class_path }
      named = @own_guides.select { it.gem == gem_name } + named if class_path.nil?

      pinned, floating = named.partition(&:pinned?)
      shown = pinned.select { it.api_version == version }
      shown = pinned.select(&:newest) if shown.empty?
      shown += floating.select(&:newest) if newest

      shown.uniq(&:url).map(&:to_link)
    end

    # Every reference in the guides, `see_also` and text links, for the build to check (see
    # Steps::CheckGuideLinks).
    # @return [Array<Entry>]
    def references = @see_also + @text_links

    private

    def entry(item, where)
      missing = ENTRY_KEYS - item.keys
      raise Malformed, "guides.json: #{where} has no #{missing.join(", ")}" unless missing.empty?

      not_text = TEXT_KEYS.reject { item[it].is_a?(String) }
      raise Malformed, "guides.json: #{where} has no text in #{not_text.join(", ")}" unless not_text.empty?

      Entry.new(**ENTRY_KEYS.to_h { [it.to_sym, item[it]] })
    end

    # Each version of a gem's own guide, as an entry that names the gem.
    def own_guide_entries(guide, index)
      where = "gem_guides[#{index}]"
      versions = guide.fetch("versions") { raise Malformed, "guides.json: #{where} has no versions" }
      versions.each_with_index.map do |version, version_index|
        missing = GEM_GUIDE_VERSION_KEYS - version.keys
        raise Malformed, "guides.json: #{where}.versions[#{version_index}] has no #{missing.join(", ")}" unless missing.empty?

        Entry.new(
          gem: guide.fetch("gem"), class_path: nil, title: guide.fetch("title"), guide: guide.fetch("title"),
          url: version["url"], family: guide.fetch("family"), version: version["version"],
          newest: version["newest"], api_version: version["api_version"]
        )
      end
    rescue KeyError => e
      raise Malformed, "guides.json: #{where} has no #{e.key}"
    end
  end
end
