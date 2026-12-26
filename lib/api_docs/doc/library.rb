# frozen_string_literal: true

module APIDocs
  module Doc
    # The extracted documentation for one gem@version, as plain data with no link to the YARD
    # registry. The pages, the sidebar tree and the search index are made from it. `overview_url` is
    # the gem's entry page (the overview, see Doc::Overview): the landing page and redirects point
    # there.
    class Library < Data.define(
      :gem_name, :version, :family, :theme, :base_url, :overview_url,
      :search_index_url, :overview, :namespaces, :nav_nodes, :search_entries
    )
    end
  end
end
