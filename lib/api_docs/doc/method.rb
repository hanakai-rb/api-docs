# frozen_string_literal: true

module APIDocs
  module Doc
    # A documented method, from YARD's method object and its @param/@return/@raise/@example tags.
    # The HTML fields (docstring_html, text_html, an example's `code_html`) hold final HTML, made at
    # extract time; `signature` is raw text, which the templates escape. `source_url` is the
    # definition on GitHub at the built tag (nil when unknown). Tag `types` are Doc::Links: a type
    # that names a class with a page (here or in another catalog gem) links to it.
    class Method < Data.define(
      :name, :scope, :signature, :anchor, :url, :source_url, :aliases,
      :docstring_html, :params, :returns, :raises, :examples
    )
      Param = Data.define(:name, :types, :text_html)
      Return = Data.define(:types, :text_html)
      Raise = Data.define(:types, :text_html)

      # `title` is precomputed ("Example" or "Example: <name>"); `code_html` is the example source
      # as a colored code block.
      Example = Data.define(:title, :code_html)
    end
  end
end
