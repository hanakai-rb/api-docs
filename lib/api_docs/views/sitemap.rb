# frozen_string_literal: true

module APIDocs
  module Views
    # The docs' sitemap.xml: one <url> for each absolute page URL. It has no layout.
    class Sitemap < View
      config.template = "sitemap"
      config.layout = false
      config.default_format = :xml

      expose :urls
    end
  end
end
