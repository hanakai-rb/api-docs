# frozen_string_literal: true

require "yaml"

module APIDocs
  # The site kit, as Steps::FetchSiteKit stores it in tmp/site-kit/: the site's header, footer and
  # head script, its CSS sources, JS bundle, fonts and logos, and its project list. The kit's
  # contract is the "Site kit" section of the site's README; ARCHITECTURE.md says how the docs use
  # each part.
  class SiteKit
    DEFAULT_DIR = APIDocs.root.join("tmp/site-kit")

    # The file in which Steps::FetchSiteKit records the SHA of the kit's commit. It is not part of
    # the kit.
    COMMIT_FILE = ".commit"

    # The end of the name of an animated logo's file: "logos/hanami-animated.svg".
    ANIMATED_LOGO_SUFFIX = "-animated.svg"

    Missing = Class.new(StandardError)

    attr_reader :dir

    def initialize(dir: DEFAULT_DIR)
      @dir = Pathname(dir)
      @files = {}
    end

    # The site header. It ends with the script that sets the wordmarks.
    def header_html = read("header.html")

    # The site footer: the <footer> element of the kit's footer file. The file ends with the site's
    # own search modal, which opens on the header's search buttons and on ⌘K. The docs open their
    # own search modal on those (templates/_global_search.html.erb), so they leave the site's out.
    def footer_html = @footer_html ||= read("footer.html").then { it[%r{\A.*</footer>\n?}m] || it }

    # A family's animated logo ("hanami", "dry", "rom"), as SVG markup to put inline in a page, or
    # nil when the kit has none (a kit from before the site published them). The kit's CSS and JS
    # animate the logo. It plays when the pointer enters the nearest element around it with the
    # class `hk-project-heading`.
    def animated_logo_html(name)
      file = dir.join("logos", "#{name}#{ANIMATED_LOGO_SUFFIX}")
      read("logos/#{file.basename}") if file.file?
    end

    # The theme script, for <head>.
    def scripts_html = read("scripts.html")

    # Every repo the site lists, in its order: ["dry-rb/dry-auto_inject", …].
    def repos
      YAML.safe_load(read("projects.yml")).map { it.fetch("repo") }
    end

    # Where the site's guides link to the API docs (`guides.json`). A kit from before the site
    # published it has none, which means no guide links. A file that is not the contract's shape
    # raises GuideLinks::Malformed.
    def guide_links
      @guide_links ||= begin
        file = dir.join("guides.json")
        file.exist? ? GuideLinks.parse(file.read) : GuideLinks.none
      end
    end

    # The full SHA of the kit's commit on the site's site-kit branch, or nil for a local kit
    # (SITE_KIT_DIR).
    def commit
      file = dir.join(COMMIT_FILE)
      file.read.strip if file.exist?
    end

    # A directory of the kit (css, js, fonts, logos).
    def path(name)
      found = dir.join(name)
      raise Missing, missing_message(found) unless found.exist?

      found
    end

    private

    # Each file is read once: every page embeds the header and footer.
    def read(name) = @files[name] ||= path(name).read

    def missing_message(path) = "#{path} is missing. Get the site kit first: `rake build`."
  end
end
