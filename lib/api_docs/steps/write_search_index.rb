# frozen_string_literal: true

require "cgi"
require "json"

module APIDocs
  module Steps
    # Merges every gem's search-index.json into the site-wide index at build/api/search-index.json,
    # and adds each entry's gem (for the result badges and the ranking). The per-gem and merged
    # indexes have the same entry fields (see Doc::SearchEntry), so the entries are not changed in
    # any other way.
    #
    # The merged index also gets one entry for each gem, of the type "gem", before the gem's own
    # entries. So a search for a gem's name finds the gem's overview page. The entry's snippet is
    # the summary from the gemspec in the checkout, as on the landing page's rows.
    class WriteSearchIndex
      def initialize(catalog:, build_dir: APIDocs.build_dir, checkout: Checkout.new)
        @catalog = catalog
        @build_dir = Pathname(build_dir)
        @checkout = checkout
      end

      def call
        entries = []
        missing = []
        @catalog.sources.each do |source|
          file = @build_dir.join(source.name, source.latest.label, "search-index.json")
          if file.file?
            entries << gem_entry(source)
            JSON.parse(file.read).each { entries << it.merge("gem" => source.name) }
          else
            missing << source.name
          end
        end

        File.write(@build_dir.join("search-index.json"), JSON.generate(entries))
        warn "  ! no search index for: #{missing.join(", ")}" unless missing.empty?
        puts "✓ search-index.json (#{entries.size} entries from #{@catalog.sources.size - missing.size} gems)"
      end

      private

      # The entry for the gem itself: its name, and its newest version's overview page. The snippet
      # is HTML in the index, so the summary's text is escaped.
      def gem_entry(source)
        summary = SourceTree.new(source:, path: @checkout.path_for(source.repo, source.latest.ref)).summary
        Doc::SearchEntry.new(
          name: source.name,
          context: "",
          type: "gem",
          url: Urls.for_version(source.name, source.latest.label).overview_url,
          snippet: summary && CGI.escapeHTML(summary)
        ).to_h.compact.transform_keys(&:to_s).merge("gem" => source.name)
      end
    end
  end
end
