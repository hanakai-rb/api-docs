# frozen_string_literal: true

require "commonmarker"
require "redcarpet"

module APIDocs
  class Extractor
    # Colors code samples the way the site colors the code in its guides. The site renders its
    # markdown with commonmarker and its syntax highlighter with no theme, which gives `<pre
    # class="syntax-highlighting">` and spans with TextMate scope classes ("keyword control ruby");
    # the site kit's content.css colors those classes, in light and dark. So the docs make the same
    # markup with the same library, and the kit's CSS does the rest.
    #
    # Every code block of a docstring or README goes through here (see Renderer), and so do @example
    # tags and constant values.
    class CodeBlocks
      OPTIONS = {plugins: {syntax_highlighter: {theme: ""}}}.freeze

      # A language name that can go in a fence's info string.
      LANGUAGE = /\A[\w+#.-]+\z/

      # The site's fix for a quirk of the highlighter (its Filters::NamespaceConstantFilter): in
      # `Dry::Core::Equalizer(:x)` the last constant gets no class, as if it were a method name. It
      # gets the class the other parts of the path have.
      ACCESSOR = %r{<span class="[^"]*\baccessor\b[^"]*">::</span>}
      NAMESPACED_CONSTANT = /(#{ACCESSOR})([A-Z][A-Za-z0-9_]*)/o

      # Redcarpet's HTML renderer, with its code blocks colored by a CodeBlocks.
      class Renderer < Redcarpet::Render::HTML
        def initialize(code_blocks:, **options)
          super(options)
          @code_blocks = code_blocks
        end

        def block_code(code, language) = @code_blocks.html(code, language)
      end

      # @param default_language [String, nil] for a block that names no
      #   language: "ruby" for docstrings, nil (plain text) for READMEs
      def initialize(default_language: nil)
        @default_language = default_language
      end

      # The code as a colored `<pre>` block. An unknown language gives an uncolored block with the
      # same frame.
      def html(code, language = nil)
        language = language.to_s.strip
        language = @default_language.to_s if language.empty?
        language = "" unless language.match?(LANGUAGE)
        code = code.to_s
        code += "\n" unless code.end_with?("\n")

        html = Commonmarker.to_html("#{fence(code)}#{language}\n#{code}#{fence(code)}\n", **OPTIONS)
        html.gsub(NAMESPACED_CONSTANT) { %(#{$1}<span class="support class ruby">#{$2}</span>) }
      end

      private

      # A fence longer than any run of backticks in the code, so the code cannot close it.
      def fence(code) = "`" * [3, code.scan(/`+/).map(&:size).max.to_i + 1].max
    end
  end
end
