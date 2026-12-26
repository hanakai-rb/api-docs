# frozen_string_literal: true

module APIDocs
  module Doc
    # A reference to another documented object. `href` is nil when the target has no page of its own
    # (a superclass like StandardError, a mixin from another gem, a cross-reference that does not
    # resolve). Such a link is rendered as plain text.
    Link = Data.define(:label, :href)
  end
end
