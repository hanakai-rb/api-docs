# frozen_string_literal: true

module APIDocs
  module Steps
    # Writes build/api/sitemap.xml: the landing page, and the overview and every namespace page of
    # each gem's newest version. Older versions stay out: their pages name the newest version as
    # canonical (see Doc::VersionMap#canonical_url). The URLs are absolute, on the origin the docs
    # are served on (APIDocs.origin, https://hanakai.org).
    #
    # The main site's robots.txt or sitemap index names this file (see DEPLOY.md); the docs site
    # does not serve hanakai.org/robots.txt.
    class WriteSitemap
      def initialize(catalog:, manifest:, build_dir: APIDocs.build_dir, origin: APIDocs.origin, view: Views::Sitemap.new)
        @catalog = catalog
        @manifest = manifest
        @build_dir = Pathname(build_dir)
        @origin = origin
        @view = view
      end

      def call
        urls = [Urls.root_url, *page_urls].map { Urls.absolute(it, origin: @origin) }
        @build_dir.mkpath
        @build_dir.join("sitemap.xml").write(@view.call(urls:).to_s)
        puts "✓ sitemap.xml (#{urls.size} URLs)"
      end

      private

      def page_urls
        @catalog.sources.flat_map { @manifest.page_urls(it.name, it.latest.label) }
      end
    end
  end
end
