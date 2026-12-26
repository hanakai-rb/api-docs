# frozen_string_literal: true

module APIDocs
  module Views
    # The page Netlify serves, with a 404 status, for a path under /api/ that has no file and no
    # redirect. It has no canonical URL: it stands for no page.
    class NotFound < View
      config.template = "not_found"

      expose :page_title, layout: true do
        "Page not found"
      end

      expose :theme, layout: true do
        "theme-hanakai"
      end

      expose :description, layout: true do
        "This page of the Hanakai API documentation does not exist."
      end

      expose :canonical_url, layout: true do
        nil
      end

      # The landing page, which lists every gem.
      expose :root_url do
        Urls.root_url
      end
    end
  end
end
