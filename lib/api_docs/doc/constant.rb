# frozen_string_literal: true

module APIDocs
  module Doc
    # A documented constant. `value_html` is its source value as a colored code block (see
    # Extractor::CodeBlocks), nil when the value is blank.
    Constant = Data.define(:name, :docstring_html, :value_html)
  end
end
