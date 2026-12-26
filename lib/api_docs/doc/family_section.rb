# frozen_string_literal: true

module APIDocs
  module Doc
    # One landing-page section: a gem family (hanami/dry/rom) with its display name, its tagline
    # and a row for each of its gems.
    FamilySection = Data.define(:slug, :name, :tagline, :gems)
  end
end
