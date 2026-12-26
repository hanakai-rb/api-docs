# frozen_string_literal: true

require "hanami/view"

module APIDocs
  module Views
    # Helpers for every template and partial. They do the small jobs that are hard to write in ERB
    # (joining rendered partials, comma-separated <code> lists). Larger work goes in the extracted
    # data (Doc::*).
    class Scope < Hanami::View::Scope
      include Hanami::View::Helpers::TagHelper

      # Doc::Links rendered (see object_page/_link) and joined with commas: the mixin and
      # child-namespace lists.
      def doc_links(links)
        links.map { render("object_page/link", link: it) }.join(", ").html_safe
      end

      # Items as comma-separated <code> elements: alias or type names.
      def code_list(items)
        items.map { tag.code(it) }.join(", ").html_safe
      end

      # A parenthesized, comma-separated list of tag types (Doc::Links, see object_page/_type), such
      # as " (Integer, nil)", or nil when untyped. The leading space is there by default (types
      # usually follow a parameter name or the word "Returns"); pass leading_space: false where the
      # types start the line.
      def type_list(types, leading_space: true)
        types = Array(types)
        return nil if types.empty?

        list = types.map { render("object_page/type", type: it) }.join(", ")
        "#{" " if leading_space}(#{list})".html_safe
      end

      # A code block (an @example's code, a constant's value), framed with its copy button (see
      # _code_block).
      def code_block(code_html)
        render("code_block", code_html:)
      end

      # The HTML (a docstring, a README) with each of its code blocks framed as #code_block frames
      # one. The extractor escapes code, so a `</pre>` in the HTML always ends a block.
      def code_blocks(html)
        html.gsub(PRE) { code_block(it) }.html_safe
      end

      PRE = %r{<pre\b[^>]*>.*?</pre>}m
      private_constant :PRE

      # Attributes for links that leave the docs. A helper rather than template text because the ERB
      # engine trims the leading space of static text that follows a code tag.
      def new_tab_attrs
        %( target="_blank" rel="noopener").html_safe
      end
    end
  end
end
