# frozen_string_literal: true

module APIDocs
  module Steps
    # Fails the build when a template uses a site JS view that the site kit's JS does not have.
    #
    # The site's JS views run on elements with a `data-defo-<name>` attribute, such as
    # `data-defo-toggle-class`. If the site renames or removes a view that a template uses, the page
    # still renders, but the widget does not work, and nothing else fails. The kit's JS registers
    # each view under its camelCase name as an object key (`toggleClass:`), so this step looks for
    # that key.
    class CheckDefoViews
      Failed = Class.new(StandardError)

      ATTRIBUTE = /\bdata-defo-([a-z0-9-]+)/

      def initialize(kit: SiteKit.new, templates_dir: APIDocs.templates_dir)
        @kit = kit
        @templates_dir = Pathname(templates_dir)
      end

      def call
        js = @kit.path("js").glob("**/*.js").map(&:read).join
        used = @templates_dir.glob("**/*.erb").flat_map { it.read.scan(ATTRIBUTE).flatten }.uniq.sort
        missing = used.reject { js.include?("#{it.gsub(/-(\w)/) { $1.upcase }}:") }
        raise Failed, "the site kit's JS has no view for: #{missing.map { "data-defo-#{it}" }.join(", ")}" if missing.any?

        puts "✓ Defo views (#{used.size} used by the templates, all in the site kit's JS)"
      end
    end
  end
end
