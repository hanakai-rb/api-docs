# frozen_string_literal: true

module APIDocs
  module Steps
    # Writes the Netlify _redirects file, at the root of the publish directory (build/_redirects).
    # Every path in it starts with the URL base path (Urls::BASE_PATH, "/api"), on both sides.
    #
    # First, the docs site's own root goes to the landing page, for someone who opens the docs
    # site's domain itself (on hanakai.org, only /api/* reaches this site):
    #
    #   /                       → /api
    #
    # Then, for each gem, in this order:
    #
    #   /api/<gem>              → the newest version's entry page
    #   /api/<gem>/latest       → the newest version's entry page
    #   /api/<gem>/latest/*     → the same page in the newest version
    #   /api/<gem>/<old>        → the nearest built minor's entry page,
    #   /api/<gem>/<old>/*      → and the same page in that minor,
    #                             for each released minor that we do not build
    #
    # A built minor needs no rule: its entry page is its overview, which is /api/<gem>/<minor>
    # itself (the file <minor>.html).
    #
    # Netlify matches a rule to a path with or without a trailing slash, so "/api/<gem>" also
    # catches "/api/<gem>/", which was the gem's URL before the docs dropped trailing slashes. Each
    # version gets an exact rule as well as its splat rule, because Netlify's docs do not say
    # whether "/api/<gem>/latest/*" matches "/api/<gem>/latest" with no slash.
    #
    # Netlify uses the first rule that matches, so the exact rules come before the splat rules. No
    # splat rule can match a built version's path today (built minors get no splat rule), but if one
    # ever did, it must not sit above the exact rule for that path. Netlify also serves a file that
    # exists before it looks at a (non-forced) rule, so a splat rule does not hide a page that
    # exists.
    #
    # All are 302s, because the set of built versions moves over time.
    class WriteRedirects
      def initialize(catalog:, manifest:, publish_dir: APIDocs.publish_dir)
        @catalog = catalog
        @manifest = manifest
        @publish_dir = Pathname(publish_dir)
      end

      def call
        missing = []
        rules = @catalog.sources.flat_map { |source|
          missing << source.name unless entry_url(source, source.latest)
          rules_for(source)
        }
        rules.unshift(["/", Urls.root_url, "302"])

        File.write(@publish_dir.join("_redirects"), rules.map { it.join("  ") }.join("\n") + "\n")
        warn "  ! no entry page for: #{missing.join(", ")}" unless missing.empty?
        puts "✓ _redirects (#{rules.size} rules)"
      end

      private

      # [from, to, status] triples for one gem, in match order. A gem with no rendered version
      # (every render failed) gets no rules.
      def rules_for(source)
        return [] if source.versions.none? { entry_url(source, it) }

        latest_entry = entry_url(source, source.latest)
        unbuilt_rules = source.unbuilt_minors.reverse.flat_map { |minor|
          version_rules(source, minor, source.nearest_built(minor).label)
        }

        [
          ([Urls.gem_url(source.name), latest_entry, "302"] if latest_entry),
          *version_rules(source, "latest", source.latest.label),
          *unbuilt_rules
        ].compact
      end

      def entry_url(source, version) = @manifest.entry_url(source.name, version.label)

      # The rules that send a version's URL, and every path under it, to another version: the exact
      # rule first, then the splat rule.
      def version_rules(source, from_label, to_label)
        [
          [Urls.for_version(source.name, from_label).base_url, Urls.for_version(source.name, to_label).base_url, "302"],
          [splat(source, from_label), splat_url(source, to_label), "302"]
        ]
      end

      # Every path under a version: "/api/dry-cli/1.3/*".
      def splat(source, label) = "#{Urls.for_version(source.name, label).base_url}/*"

      # The same path under another version: "/api/dry-cli/1.4/:splat".
      def splat_url(source, label) = "#{Urls.for_version(source.name, label).base_url}/:splat"
    end
  end
end
