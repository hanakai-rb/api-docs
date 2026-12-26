# frozen_string_literal: true

module APIDocs
  module Doc
    # One entry in a page's "On this page" column (templates/_toc_headings.html.erb, a copy of the
    # site's guide table of contents): a heading's plain `text`, the `anchor` (its id) on the page,
    # and the entries under it (Doc::Headings; empty for most).
    Heading = Data.define(:text, :anchor, :children)
  end
end
