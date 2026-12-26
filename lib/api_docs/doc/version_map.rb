# frozen_string_literal: true

module APIDocs
  module Doc
    # Every built version of one gem, newest first, and the pages each one has. It answers "where is
    # this page in the other versions?" for the version picker and the old-version banner, with no
    # further lookups.
    #
    # Steps::RenderGems builds it after it extracts all of a gem's versions, and before it writes
    # any page.
    class VersionMap < Data.define(:versions)
      # One built version: its label, its entry page (the overview), and the namespace paths that
      # have a page in it.
      Version = Data.define(:label, :base_url, :entry_url, :page_paths) do
        # The page for `page_path` in this version, else the entry page. A nil `page_path` (the
        # overview page itself) gives the entry page.
        def url_for(page_path)
          return entry_url unless page_paths.include?(page_path)

          Urls.new(base_url:).page_url(page_path)
        end
      end

      # Every built version has an entry page, its overview, even one with no public API (e.g.
      # hanami-reloader 3.1, all `@api private`), so every version is in the map.
      #
      # @param libraries [Array<Doc::Library>] one gem's versions, oldest first
      #   (the order of GemSource#versions)
      def self.for(libraries)
        versions = libraries.reverse.map { |library|
          Version.new(
            label: library.version,
            base_url: library.base_url,
            entry_url: library.overview_url,
            page_paths: library.namespaces.to_set(&:path)
          )
        }
        new(versions:)
      end

      # A link to each version, newest first.
      # @param current [String] the label of the version being viewed
      # @param page_path [String, nil] the namespace path of the page being viewed
      # @return [Array<Doc::VersionLink>]
      def links(current:, page_path:)
        versions.map { link(it, current:, page_path:) }
      end

      # A link to the newest version, or nil when `current` is the newest.
      # @return [Doc::VersionLink, nil]
      def newer_link(current:, page_path:)
        newest = versions.first
        return nil if newest.nil? || newest.label == current

        link(newest, current:, page_path:)
      end

      # Is `label` the newest version?
      def newest?(label) = versions.first&.label == label

      # The URL that search engines should index for a page: the same page in the newest version
      # when that version has it, else the page itself. A nil `page_path` is the overview, which
      # every version has.
      # @return [String]
      def canonical_url(current:, page_path:)
        newest = versions.first
        return newest.url_for(page_path) if page_path.nil? || newest.page_paths.include?(page_path)

        versions.find { it.label == current }.url_for(page_path)
      end

      private

      def link(version, current:, page_path:)
        VersionLink.new(label: version.label, url: version.url_for(page_path), current: version.label == current)
      end
    end
  end
end
