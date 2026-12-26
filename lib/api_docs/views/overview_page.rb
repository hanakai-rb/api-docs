# frozen_string_literal: true

module APIDocs
  module Views
    # A gem version's overview page (its entry page): the README, with the gem's sidebar beside it.
    class OverviewPage < View
      config.template = "overview_page"

      expose :library

      # The breadcrumb row: API alone (the page's title is the gem).
      expose :breadcrumbs do
        Doc::Breadcrumb.trail
      end

      # The site's guides for this gem (see GuideLinks#for_page): its own guide, and the guides that
      # name the gem, for the "See also" block above the README.
      expose :guide_links do |library:, versions:, context:|
        context.guide_links.for_page(
          gem_name: library.gem_name, version: library.version, newest: versions.newest?(library.version)
        )
      end

      expose :see_also_heading do
        SEE_ALSO_HEADING
      end

      # The "On this page" column: the "See also" block when the page has one, then the README's
      # headings.
      expose :headings do |guide_links, library:|
        [(SEE_ALSO_HEADING unless guide_links.empty?), *library.overview.headings].compact
      end

      expose :page_title, layout: true do |library:|
        "#{library.gem_name} #{library.version}"
      end

      expose :theme, layout: true do |library:|
        library.theme
      end

      # The gemspec summary, else a plain line about the page.
      expose :description, layout: true do |library:|
        library.overview.description || "API documentation for #{library.gem_name} #{library.version}."
      end

      # The newest version's overview, also on an older version's overview.
      expose :canonical_url, layout: true do |library:, versions:|
        versions.canonical_url(current: library.version, page_path: nil)
      end

      # The version picker's links (newest first), each to that version's overview. `versions` is
      # the gem's Doc::VersionMap.
      expose :version_links do |library:, versions:|
        versions.links(current: library.version, page_path: nil)
      end

      # The newest version's overview, for the old-version banner; nil on the newest.
      expose :newer_version do |library:, versions:|
        versions.newer_link(current: library.version, page_path: nil)
      end
    end
  end
end
