# frozen_string_literal: true

require "dry/inflector"
require "hanami/view"

module APIDocs
  module Views
    # Values available to every template: the site's header, footer and head script from the site
    # kit (the layout embeds them raw), the published asset names (see AssetManifest), and the
    # site-wide URLs (see Urls).
    #
    # The kit and the asset map are read on first use, not here, so that loading the views needs
    # neither. Each keeps what it reads, so each file is read once per process, not once per page.
    class Context < Hanami::View::Context
      # @param origin [String] the scheme and host the docs are served on,
      #   for absolute URLs (canonical links)
      def initialize(kit: SiteKit.new, assets: AssetManifest.new, origin: APIDocs.origin, **)
        super(**)
        @kit = kit
        @assets = assets
        @origin = origin
      end

      def site_header_html = @kit.header_html

      def site_footer_html = @kit.footer_html

      def site_scripts_html = @kit.scripts_html

      # A family's animated logo as inline SVG, or nil when the kit has none (see SiteKit).
      def animated_logo_html(family) = @kit.animated_logo_html(family)

      # Where the site's guides link to the docs (a GuideLinks), for the gem pages' "See also"
      # block.
      def guide_links = @kit.guide_links

      # The URL base path ("/api"), for the scripts that build URLs.
      def base_path = Urls::BASE_PATH

      # An asset by its plain path: "css/docs.css" → "/api/assets/css/docs-<hash>.css".
      def asset_url(path) = Urls.asset_url(@assets[path])

      # A URL of ours as an absolute URL: "/api" → "https://hanakai.org/api".
      def absolute_url(url) = Urls.absolute(url, origin: @origin)

      # The merged search index, for the site-wide search.
      def search_index_url = Urls.search_index_url

      # The tag helper's builder gets its inflector from the context. In a Hanami app the app gives
      # one; here there is no app, so the context makes its own.
      def inflector = @inflector ||= Dry::Inflector.new
    end
  end
end
