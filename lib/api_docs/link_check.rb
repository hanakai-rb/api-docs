# frozen_string_literal: true

require "cgi/escape"
require "uri"

module APIDocs
  # Finds the dead internal links in a built site: each `href` or `src` in the built HTML that
  # points under the URL base path (/api) and has no file behind it, even after the `_redirects`
  # rules apply.
  #
  # It guards a rule for all code that makes links: link only to a page that the build makes, and
  # show anything else as plain text.
  #
  # What it does not check: links that leave the site (a scheme, "//"), anchors ("#…"), and
  # root-relative links outside the base path (the site kit's header and footer link to the main
  # site, "/learn", which this build does not hold).
  #
  # It reads the URLs from the HTML with a pattern, not a parser (Urls::URL_ATTRIBUTE says why that
  # is enough).
  class LinkCheck
    # One dead link: the page it is on (a URL), and where it points.
    Dead = Data.define(:page, :url)

    # Redirect hops to follow before a link counts as dead (a loop).
    MAX_HOPS = 5

    # One `_redirects` rule. A `from` that ends in "/*" matches every path under it, and the rest of
    # the path replaces ":splat" in `to`.
    Rule = Data.define(:from, :to) do
      def target(path)
        if from.end_with?("/*")
          prefix = from.delete_suffix("*")
          to.sub(":splat", path.delete_prefix(prefix)) if path.start_with?(prefix)
        elsif path == from
          to
        end
      end
    end

    def initialize(publish_dir: APIDocs.publish_dir, base_path: Urls::BASE_PATH)
      @publish_dir = Pathname(publish_dir)
      @base_path = base_path
      @alive = {}
    end

    # @return [Array<Dead>] in page order
    def call
      pages.flat_map { |file|
        page = "/#{file.relative_path_from(@publish_dir)}"
        urls(file).filter_map { |url| Dead.new(page:, url:) if dead?(page, url) }
      }
    end

    # The number of pages the check reads.
    def page_count = pages.size

    # Does a reader who follows `url` (a path under the base path, such as
    # "/api/hanami-view/latest/hanami/view/part") get a page, directly or by redirects?
    # Steps::CheckGuideLinks asks this for each link from the site's guides.
    def page?(url) = alive?(URI::RFC2396_PARSER.unescape(URI(url).path))

    private

    def pages = @pages ||= @publish_dir.glob("**/*.html").sort

    def urls(file)
      file.read.scan(Urls::URL_ATTRIBUTE).map { |_name, double, single| CGI.unescapeHTML(double || single) }.uniq
    end

    def dead?(page, url)
      return false if url.empty? || url.match?(Urls::OUTWARD)

      path = URI::RFC2396_PARSER.unescape(URI.join("https://docs.invalid#{page}", url).path)
      return false unless path == @base_path || path.start_with?("#{@base_path}/")

      !alive?(path)
    rescue URI::Error
      true
    end

    # Is there a file at `path`, directly or by redirects?
    def alive?(path, hops: 0)
      @alive.fetch(path) do
        @alive[path] = file?(path) || redirected?(path, hops)
      end
    end

    # The page of a URL is a file with ".html" added (see Urls.file_path); an asset is its own
    # file. A path with a trailing slash has neither, so a link with a trailing slash counts as
    # dead, even though Netlify would redirect it.
    def file?(path)
      @publish_dir.join(path.delete_prefix("/")).file? || @publish_dir.join(Urls.file_path(path)).file?
    end

    def redirected?(path, hops)
      return false if hops >= MAX_HOPS

      target = rules.lazy.filter_map { it.target(path) }.first
      return false if target.nil?

      target.match?(Urls::OUTWARD) || alive?(URI(target).path, hops: hops + 1)
    end

    def rules
      @rules ||= begin
        file = @publish_dir.join("_redirects")
        lines = file.file? ? file.readlines(chomp: true) : []
        lines.reject { it.strip.empty? || it.start_with?("#") }.map { Rule.new(*it.split.first(2)) }
      end
    end
  end
end
