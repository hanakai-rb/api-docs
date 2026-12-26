# frozen_string_literal: true

module APIDocs
  module Doc
    # A gem's overview page: its entry page, made from the README. `description` is the gemspec
    # summary (nil when unknown); `readme_html` is final HTML, "" when the gem has no README (the
    # page then shows only the name, description and links). `headings` are the README's headings
    # (Doc::Headings), for the page's "On this page" column.
    Overview = Data.define(:description, :readme_html, :headings, :source_url, :rubygems_url)
  end
end
