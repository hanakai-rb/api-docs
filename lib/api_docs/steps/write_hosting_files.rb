# frozen_string_literal: true

module APIDocs
  module Steps
    # Writes the two files for the host, at the root of the publish directory: Netlify's `_headers`
    # (cache rules) and `robots.txt`.
    #
    # _headers: each file whose name holds a content hash (see AssetManifest) is cached for a year
    # and never checked again. The fonts keep their names, so they get a week. Everything else (the
    # pages, the search indexes, sitemap.xml) keeps Netlify's default, "public, max-age=0,
    # must-revalidate" with an ETag: a browser checks each time, and a deploy shows at once. The
    # rules must not overlap, because Netlify combines the values of all the rules that match a
    # path. The main site proxies /api/* and passes these headers through; its own _headers do not
    # apply to proxied responses (see DEPLOY.md).
    #
    # robots.txt: on hanakai.org, /robots.txt is the main site's, and only /api/* reaches this site.
    # So this file is served only on the docs site's own Netlify domain, and it keeps crawlers off
    # that copy.
    class WriteHostingFiles
      # A year, the longest that HTTP caches use.
      IMMUTABLE = "public, max-age=31536000, immutable"

      # A week, for the fonts, whose names do not change with their content.
      FONTS = "public, max-age=604800"

      # Asset directory => its Cache-Control. Only hashed files are in the immutable ones (see
      # Steps::CompileAssets).
      CACHE_RULES = {
        "css" => IMMUTABLE,
        "js" => IMMUTABLE,
        "logos" => IMMUTABLE,
        "fonts" => FONTS
      }.freeze

      def initialize(publish_dir: APIDocs.publish_dir, origin: APIDocs.origin)
        @publish_dir = Pathname(publish_dir)
        @origin = origin
      end

      def call
        @publish_dir.mkpath
        @publish_dir.join("_headers").write(headers)
        @publish_dir.join("robots.txt").write(robots)
        puts "✓ _headers (#{CACHE_RULES.size} rules) and robots.txt"
      end

      private

      def headers
        rules = CACHE_RULES.map { |dir, value| "#{Urls.asset_url("#{dir}/*")}\n  Cache-Control: #{value}\n" }
        <<~HEADERS + rules.join("\n")
          # Written by Steps::WriteHostingFiles. Hashed assets are immutable;
          # every other file keeps Netlify's default (max-age=0, must-revalidate).

        HEADERS
      end

      def robots
        <<~ROBOTS
          # The docs are served at #{Urls.absolute(Urls.root_url, origin: @origin)},
          # where the main site's robots.txt applies. This copy, on the docs
          # site's own domain, is not for crawlers.
          User-agent: *
          Disallow: /
        ROBOTS
      end
    end
  end
end
