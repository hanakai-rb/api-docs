# frozen_string_literal: true

module APIDocs
  module Doc
    # A link from an API page to a site guide, or a page of a guide, that names it
    # (templates/_see_also.html.erb; GuideLinks chooses them). `title` is the guide page's title
    # ("Parts"), `guide` its guide's title ("Views"), and `url` the site's root-relative URL
    # ("/learn/hanami/v3.1/views/parts").
    GuideLink = Data.define(:title, :guide, :url) do
      # Is the guide's name worth showing beside the title? Not when the link is to the guide itself
      # ("Views" in the Views guide).
      def names_guide? = title != guide
    end
  end
end
