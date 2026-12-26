# frozen_string_literal: true

module APIDocs
  module Doc
    # A documented class or module, which has one page. `primary_file` is the main file that defines
    # it, and `source_url` that definition on GitHub (both nil when unknown). `summary` is the
    # docstring's first sentence as plain text, for the page's meta description (nil when
    # undocumented). `superclass` is a Link or nil; `mixins` and `children` are Links;
    # `constants`/`class_methods`/`instance_methods` hold only the public, documented members,
    # sorted.
    Namespace = Data.define(
      :path, :name, :kind, :kind_label, :url,
      :superclass, :primary_file, :source_url, :mixins, :summary, :docstring_html,
      :children, :constants, :class_methods, :instance_methods
    )
  end
end
