# frozen_string_literal: true

module APIDocs
  module Doc
    # One row of the search index. Both client-side searches read this shape: the per-gem index
    # (assets/js/docs-search.js) and the merged site-wide index (assets/js/global-search.js), which
    # Steps::WriteSearchIndex builds by concatenating the per-gem files and tagging each entry with
    # its gem. assets/js/search-core.js makes the other values (the qualified name, the display
    # title) from these fields:
    #   name    — the unqualified name, no "."/"#" prefix ("View", "call", "[]=")
    #   context — the owner namespace's path ("Hanami::View", "" at top level)
    #   type    — class | module | constant | instance_method | class_method. The merged index
    #             also has one "gem" entry for each gem (see Steps::WriteSearchIndex): the name
    #             is the gem's name, and the URL is the gem's overview page.
    #   url     — absolute, from Urls
    #   snippet — the docstring's first sentence as inline HTML, or nil when
    #             undocumented (nil is dropped from the JSON, not serialized)
    # The order of the fields here is the order of the keys in the JSON. The scripts depend on it.
    SearchEntry = Data.define(:name, :context, :type, :url, :snippet)
  end
end
