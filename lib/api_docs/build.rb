# frozen_string_literal: true

module APIDocs
  # The full build: runs the steps in lib/api_docs/steps/ in order.
  #
  # The site kit comes first, because the catalog, the layout and the CSS read it. The assets come
  # before the pages, because each page names the hashed asset files. The guide links check comes
  # last, because it needs the pages and `_redirects`.
  #
  # `only` is a comma-separated list of gem names, from `GEMS`. The build then renders only those
  # gems, and keeps the checkouts of the others.
  class Build
    def initialize(only: nil)
      @only = only
    end

    def call
      Steps::FetchSiteKit.new.call
      Steps::CheckDefoViews.new.call
      Steps::CompileAssets.new.call

      # The gem list comes from the kit. To resolve the versions, the catalog asks each repo for its
      # tags.
      catalog = Catalog.load(only: @only).resolve_versions
      Steps::RenderGems.new(catalog:, prune_checkouts: @only.to_s.strip.empty?).call

      manifest = Manifest.load
      Steps::RenderLanding.new(catalog:, manifest:).call
      Steps::RenderNotFound.new.call
      Steps::WriteRedirects.new(catalog:, manifest:).call
      Steps::WriteHostingFiles.new.call
      Steps::WriteSiteKitCommit.new.call
      Steps::WriteSitemap.new(catalog:, manifest:).call
      Steps::WriteSearchIndex.new(catalog:).call
      Steps::CheckGuideLinks.new.call
    end
  end
end
