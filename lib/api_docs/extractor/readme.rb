# frozen_string_literal: true

require "cgi/escape"
require "redcarpet"

module APIDocs
  class Extractor
    # Renders a gem's README for its overview page. The markdown goes through the same Redcarpet
    # setup as docstrings (but no `{Ref}` cross-links: README code samples use braces freely). Then
    # these changes, for a README inside a docs page:
    #
    # - relative links and images point at GitHub at the built tag, since the files they name are
    #   not part of the docs
    # - an `http://` image loads over `https://`: the page is served over HTTPS, and a browser
    #   blocks or flags a plain HTTP image there
    # - the README's leading H1 goes: the page has its own heading
    # - badge rows go: at the top, any row of images (CI and chat badges, a logo), and anywhere else
    #   a paragraph of nothing but badges (a "Status" section). A badge shows the state of the
    #   repo's main branch today, not of the version that the page documents. A "Status" heading
    #   that is left with nothing under it goes too.
    #
    # These work on the rendered HTML's attributes and blocks only. Redcarpet escapes code samples,
    # so a quote in code does not look like an attribute here.
    class Readme
      # A README's code blocks are colored when they name a language; one with no language stays
      # plain (it is often a shell session or output).
      MARKDOWN = Redcarpet::Markdown.new(
        CodeBlocks::Renderer.new(code_blocks: CodeBlocks.new, escape_html: false, with_toc_data: true),
        **Docstrings::EXTENSIONS
      )

      # Leading whitespace and HTML comments (repo-sync's marker comment).
      LEADING_FILLER = /\A(?:\s+|<!--.*?-->)*/m

      # The first block, when it is the README's title.
      LEADING_H1 = %r{\A<h1\b[^>]*>.*?</h1>}m

      # A paragraph (or centered div) holding nothing but images, optionally wrapped in links: a row
      # of badges, or a logo.
      IMAGE_BLOCK = %r{<(p|div)\b[^>]*>(?:\s|<br\s*/?>|<a\b[^>]*>\s*<img\b[^>]*>\s*</a>|<img\b[^>]*>)*</\1>}m

      # The same, as the first block.
      LEADING_IMAGE_BLOCK = /\A#{IMAGE_BLOCK}/

      # The image of a badge: from a badge service, or a CI badge (GitHub Actions' ".../badge.svg").
      BADGE_SRC = %r{
        \Ahttps?://(?:[^/]*\.)?
        (?:shields\.io|badge\.fury\.io|inch-ci\.org|codeclimate\.com|travis-ci\.(?:org|com)|
           codecov\.io|coveralls\.io|depfu\.com|gitter\.im|circleci\.com|gemnasium\.com|hakiri\.io)/
        |/badge\.(?:svg|png)(?:\?|\z)
      }xi

      # The `src` of an image tag.
      IMAGE_SRC = /<img\b[^>]*?\bsrc="([^"]*)"/

      # A "Status" heading, and the level of the heading after it (nil at the end of the README).
      STATUS_HEADING = %r{<h([1-6])\b[^>]*>\s*Status\s*</h\1>\s*(?=<h([1-6])\b|\z)}i

      # A heading with the id that Redcarpet's `with_toc_data` gives it: the level, the id and the
      # inner HTML.
      HEADING = %r{<h([1-6]) id="([^"]+)">(.*?)</h\1>}m

      # @param github [GitHubUrls] the repo at the built tag
      # @param dir [String] the README's directory relative to the repo root
      def initialize(github:, dir: ".")
        @github = github
        @dir = dir
      end

      # README markdown → HTML for the overview page; "" when blank.
      def html(markdown)
        return "" if markdown.to_s.strip.empty?

        html = MARKDOWN.render(markdown)
        html = drop_leading_title_and_badges(html)
        html = drop_badge_sections(html)
        html.gsub(Urls::URL_ATTRIBUTE) do
          name, double, single = Regexp.last_match.captures
          quote = double ? '"' : "'"
          "#{name}=#{quote}#{resolve(name, double || single)}#{quote}"
        end
      end

      # The headings of the README's HTML (from #html), for the overview page's "On this page"
      # column: each heading of the highest level that the README has, with the headings of the next
      # level under it. Deeper headings, and headings with no text, are left out.
      # @return [Array<Doc::Heading>]
      def headings(html)
        found = html.scan(HEADING).filter_map { |level, anchor, inner|
          text = CGI.unescapeHTML(inner.gsub(/<[^>]*>/, "")).gsub(/\s+/, " ").strip
          [level.to_i, Doc::Heading.new(text:, anchor:, children: [])] unless text.empty?
        }
        top = found.map(&:first).min
        found.each_with_object([]) do |(level, heading), entries|
          if level == top || (level == top + 1 && entries.empty?)
            entries << heading
          elsif level == top + 1
            entries[-1] = entries[-1].with(children: [*entries[-1].children, heading])
          end
        end
      end

      private

      attr_reader :github, :dir

      def drop_leading_title_and_badges(html)
        html = html.sub(LEADING_FILLER, "")
        html = html.sub(LEADING_H1, "").sub(LEADING_FILLER, "")
        html = html.sub(LEADING_IMAGE_BLOCK, "").sub(LEADING_FILLER, "") while html.match?(LEADING_IMAGE_BLOCK)
        html
      end

      # Drops each paragraph of nothing but badges, and then each "Status" heading with no content
      # left under it (the next heading is of the same level or higher, or there is none).
      def drop_badge_sections(html)
        html = html.gsub(/#{IMAGE_BLOCK}\s*/o) { |block| badges?(block) ? "" : block }
        html.gsub(STATUS_HEADING) { |heading| ($2.nil? || $2 <= $1) ? "" : heading }
      end

      def badges?(block)
        sources = block.scan(IMAGE_SRC).flatten
        sources.any? && sources.all? { it.match?(BADGE_SRC) }
      end

      # A relative URL as GitHub at the tag: links open the file page, images load the raw file. A
      # leading "/" means the repo root, as on GitHub. An `http://` image loads over HTTPS.
      def resolve(attribute, url)
        return url.sub(/\Ahttp:/i, "https:") if attribute == "src" && url.match?(/\Ahttp:/i)
        return url if url.empty? || url.match?(Urls::OUTWARD)

        path = url.start_with?("/") ? url.delete_prefix("/") : File.join(dir, url)
        path = Pathname(path).cleanpath.to_s
        (attribute == "src") ? github.raw(path) : github.blob(path)
      end
    end
  end
end
