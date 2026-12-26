# frozen_string_literal: true

module APIDocs
  module Doc
    # One gem's row on the landing page. `documented` is false when the gem has no pages (its
    # render failed): `href` then points at its GitHub source instead of its overview page.
    GemRow = Data.define(:name, :href, :documented, :version_label, :description)
  end
end
