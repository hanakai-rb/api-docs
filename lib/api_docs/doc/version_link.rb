# frozen_string_literal: true

module APIDocs
  module Doc
    # A link to one built version of a gem, for the version picker and the old-version banner. `url`
    # is the same page in that version when it has one, else that version's entry page. `current`
    # marks the version being viewed.
    VersionLink = Data.define(:label, :url, :current)
  end
end
