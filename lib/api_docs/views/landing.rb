# frozen_string_literal: true

module APIDocs
  module Views
    # The landing page: a section for each family, each with a row for each gem that links to the
    # gems' entry pages.
    class Landing < View
      config.template = "landing"

      expose :families

      expose :page_title, layout: true do
        "API documentation"
      end

      expose :theme, layout: true do
        "theme-hanakai"
      end

      expose :description, layout: true do
        "API documentation for the Ruby gems of Hanami, Dry and Rom."
      end

      expose :canonical_url, layout: true do
        Urls.root_url
      end
    end
  end
end
