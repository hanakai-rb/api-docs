# frozen_string_literal: true

module APIDocs
  module Doc
    # One part of the breadcrumb row above a gem page's title (templates/_breadcrumbs.html.erb, a
    # copy of the site's breadcrumbs on a guide page). Like the site's row, it is short and always
    # the same depth: it says where the page sits, and the sidebar and the title show the rest.
    Breadcrumb = Data.define(:label, :url) do
      # "API" (the docs index) on a gem's overview page; "API" and the gem (its version's overview)
      # on a namespace's page.
      #
      # @param library [Doc::Library, nil] the gem, on a namespace's page
      # @return [Array<Doc::Breadcrumb>]
      def self.trail(library: nil)
        parts = [new(label: "API", url: Urls.root_url)]
        parts << new(label: library.gem_name, url: library.overview_url) if library
        parts
      end
    end
  end
end
