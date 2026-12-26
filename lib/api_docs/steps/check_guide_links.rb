# frozen_string_literal: true

module APIDocs
  module Steps
    # Reports the site's guides' references to API pages that do not exist. The site cannot know
    # which pages the docs build; the docs can. So after the build, each `see_also` item and
    # `//api/` link in the kit's `guides.json` (GuideLinks#references) is checked:
    #
    # - its gem must be in the catalog;
    # - the URL that the site links to (GuideLinks::Entry#api_url, at the entry's `api_version`)
    #   must give a page, directly or by the `_redirects` rules (LinkCheck#page?). So a minor that
    #   we do not build follows the redirect to the nearest built one, as a reader does.
    #
    # Each dead reference is listed with the guide page that holds it, so that an author can fix it.
    # They are warnings, not failures, also in strict mode: the docs build cannot fix the site's
    # content, and a typo in a guide must not stop a gem's docs from deploying. A class that a new
    # gem version removes also makes a dead reference, and the docs for that version must still go
    # out.
    #
    # A reference to a gem that this build did not render (because of `GEMS`, or because the gem
    # failed) is not checked, and the summary says how many.
    class CheckGuideLinks
      def initialize(
        guide_links: SiteKit.new.guide_links,
        catalog_gems: Catalog.load.sources.map(&:name),
        manifest: Manifest.load,
        link_check: LinkCheck.new
      )
        @guide_links = guide_links
        @catalog_gems = catalog_gems
        @manifest = manifest
        @link_check = link_check
      end

      def call
        references = @guide_links.references.uniq { [it.url, it.reference, it.api_version] }
        unbuilt, checked = references.partition { built_elsewhere?(it) }
        dead = checked.filter_map { |entry| problem(entry)&.then { [entry, it] } }

        dead.each { |entry, problem| warn "  ! #{entry.url}: #{entry.reference}: #{problem}" }
        report(checked:, dead:, unbuilt:)
      end

      private

      # In the catalog, but not rendered in this build.
      def built_elsewhere?(entry)
        @catalog_gems.include?(entry.gem) && !@manifest.gem_names.include?(entry.gem)
      end

      # Why the reference is dead, or nil when it is not.
      def problem(entry)
        return "the API docs have no gem #{entry.gem}" unless @catalog_gems.include?(entry.gem)

        "no page at #{entry.api_url}" unless @link_check.page?(entry.api_url)
      end

      def report(checked:, dead:, unbuilt:)
        skipped = unbuilt.empty? ? "" : "; #{unbuilt.size} not checked, as their gems are not in this build"
        if dead.empty?
          puts "✓ guide links (#{checked.size} references from the site's guides, none dead#{skipped})"
        else
          warn "! guide links: #{dead.size} of #{checked.size} references from the site's guides are dead" \
            "#{skipped}. This is only a warning: fix them in the site's guides."
        end
      end
    end
  end
end
