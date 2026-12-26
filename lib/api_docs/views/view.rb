# frozen_string_literal: true

require "hanami/view"

module APIDocs
  module Views
    # The base view: ERB templates under templates/, each in the layout
    # (templates/layouts/app.html.erb: the site's header and footer around each page's content).
    class View < Hanami::View
      config.paths = [APIDocs.templates_dir.to_s]
      config.layout = "app"
      config.default_context = Context.new
      config.scope_class = Scope

      # The heading of a gem page's "See also" block (templates/_see_also), and its entry in the "On
      # this page" column.
      SEE_ALSO_HEADING = Doc::Heading.new(text: "See also", anchor: "see-also", children: [])
    end
  end
end
