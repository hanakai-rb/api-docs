# frozen_string_literal: true

require "cgi/escape"
require "redcarpet"

module APIDocs
  class Extractor
    # Renders YARD docstrings and tag texts to HTML: markdown, with `{Ref}` / `{Ref label}`
    # cross-links resolved in the prose. It escapes HTML itself (#esc), which no other code in lib/
    # does: its output is inline HTML inside Redcarpet's output, so it cannot go through a template.
    #
    # A `{…}` in code is code (`h = {a: 1}`, `map { |x| x }`), so only markdown can tell a cross-ref
    # from code. Each `{…}` first becomes a token that holds its text and that markdown leaves
    # alone. Then the renderer puts the text back in each code block, and after markdown, the text
    # goes back in each code span, and each token left (in the prose) becomes its link.
    #
    # A link needs a target page here too (see "General rules" in ARCHITECTURE.md). A markdown link
    # that a docstring writes itself, to a relative or root-relative URL ("dry-monads",
    # "/gems/dry-monads"), was written for some other site, so it renders as its plain text. The
    # links that stay are those that leave the docs (a scheme, "//"), those to an anchor on the same
    # page ("#…"), and those under our base path, which is where every resolved `{Ref}` points.
    class Docstrings
      # The markdown dialect for all gem prose (docstrings and READMEs).
      EXTENSIONS = {fenced_code_blocks: true, autolink: true, tables: true, no_intra_emphasis: true}.freeze

      # Code blocks in docstrings are Ruby unless they name a language.
      CODE_BLOCKS = CodeBlocks.new(default_language: "ruby")

      # A `{Ref}` or `{Ref label}`. The label can wrap onto the next line, but neither part holds a
      # backtick or a blank line, so a match never reaches across the edge of a code span or a code
      # block.
      REF = /\{([^}\s`]+)(?:\s+((?:[^}\n`]|\n(?![ \t]*\n))+))?\}/

      # A `{…}` while markdown runs: its text, hex-encoded, between two private-use characters, so
      # that no markdown rule acts on it.
      TOKEN = /\u{E000}(\h+)\u{E001}/

      # A code span, as Redcarpet writes it.
      CODE_SPAN = %r{<code>(.*?)</code>}m

      # The markdown renderer for docstrings: a code block gets its `{…}` back as code before it is
      # colored.
      class Renderer < CodeBlocks::Renderer
        def block_code(code, language) = super(Docstrings.untokenize(code), language)
      end

      MARKDOWN = Redcarpet::Markdown.new(Renderer.new(code_blocks: CODE_BLOCKS, escape_html: false), **EXTENSIONS)

      # A link and its content. Anchors do not nest, so the first `</a>` ends it.
      LINK = %r{<a\b[^>]*?\bhref="([^"]*)"[^>]*>(.*?)</a>}m

      # An HTML tag, for the plain-text summary.
      TAG = /<[^>]*>/

      # @param resolve_ref [#call] maps a cross-ref string to a URL (or nil
      #   when the target isn't rendered)
      def initialize(resolve_ref:)
        @resolve_ref = resolve_ref
      end

      # Each `{…}` in `text` as a token.
      def self.tokenize(text) = text.gsub(REF) { "\u{E000}#{it.unpack1("H*")}\u{E001}" }

      # Each token in `text` as its `{…}` again.
      def self.untokenize(text) = text.gsub(TOKEN) { decode($1) }

      def self.decode(hex) = [hex].pack("H*").force_encoding(Encoding::UTF_8)

      # Block-level markdown → HTML; "" when blank.
      def html(text)
        text = text.to_s
        text.strip.empty? ? "" : gate_links(render(text))
      end

      # Inline markdown for tag texts (the surrounding <p> stripped).
      def inline_html(text)
        gate_links(render(text.to_s)).sub(/\A<p>/, "").sub(%r{</p>\s*\z}, "").strip
      end

      # Inline markdown for search snippets: like #inline_html, but with no links. Cross-refs and
      # markdown links render as plain text, because a snippet sits inside its result row's <a>, and
      # links cannot nest.
      def snippet_html(text)
        html = render(text.to_s, link: false).sub(/\A<p>/, "").sub(%r{</p>\s*\z}, "").strip
        unlink(html) { false }
      end

      # A colored Ruby code block: an @example's code, a constant's value.
      def code_html(code) = CODE_BLOCKS.html(code)

      # Plain text, for a meta description: the snippet with its tags removed and its entities
      # decoded (the template escapes it again).
      def text(text)
        CGI.unescapeHTML(snippet_html(text).gsub(TAG, "")).squeeze(" ").strip
      end

      private

      # Unwraps each local link we did not make: the link goes, its content stays.
      def gate_links(html)
        unlink(html) { |href| href.match?(Urls::OUTWARD) || href.start_with?("#{Urls::BASE_PATH}/") }
      end

      # Unwraps each link for which the block (given the href) is false.
      def unlink(html)
        html.gsub(LINK) do |link|
          href, content = Regexp.last_match.captures
          yield(href) ? link : content
        end
      end

      # Markdown, with the `{…}` kept as code in code and resolved in prose.
      def render(text, link: true)
        html = MARKDOWN.render(self.class.tokenize(text))
        html = html.gsub(CODE_SPAN) { |span| span.gsub(TOKEN) { esc(self.class.decode($1)) } }
        html.gsub(TOKEN) { ref_html(self.class.decode($1), link:) }
      end

      # A `{Ref}` in prose: a link to its page, else its label as text.
      def ref_html(source, link:)
        ref, label = source.match(REF).captures
        label ||= ref
        href = link && @resolve_ref.call(ref)
        href ? %(<a href="#{href}"><code>#{esc label}</code></a>) : esc(label)
      end

      # Escapes text as Redcarpet does.
      def esc(s) = CGI.escapeHTML(s.to_s)
    end
  end
end
