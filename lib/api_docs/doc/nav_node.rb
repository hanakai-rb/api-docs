# frozen_string_literal: true

module APIDocs
  module Doc
    # One row in the sidebar tree. A root (no displayed ancestor) sits at depth 0 and is labeled by
    # its full path; every other row is labeled by its bare name and indented by `depth`. `url` is
    # nil for a collapsed pass-through module (e.g. `Hanami::Extensions`): it has no page, and shows
    # as a heading with no link above its children.
    NavNode = Data.define(:path, :label, :depth, :url)
  end
end
