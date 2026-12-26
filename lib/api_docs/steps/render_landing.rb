# frozen_string_literal: true

require "fileutils"

module APIDocs
  module Steps
    # Writes the landing page (build/api.html, the file of the URL /api) through Views::Landing: each family's gem
    # rows, with entry URLs from the manifest and one-line descriptions from the gemspec summaries
    # in the checkouts.
    class RenderLanding
      # The family names and taglines that the page shows. The taglines are those of the site's
      # /learn page.
      FAMILY_NAMES = {"hanami" => "Hanami", "dry" => "Dry", "rom" => "Rom"}.freeze
      FAMILY_TAGLINES = {
        "hanami" => "A complete framework for building apps with structure and clarity.",
        "dry" => "Validation, types, functional patterns and more, for robust code in any Ruby app.",
        "rom" => "A powerful, flexible persistence toolkit that keeps your domain logic clean."
      }.freeze

      # @param catalog [Catalog] version-resolved catalog (only the gems in `GEMS`, when it is set)
      # @param manifest [Manifest] the gem versions recorded by the render step
      # @param context [Views::Context] gives the layout the site kit's header
      #   and footer
      def initialize(catalog:, manifest:, checkout: Checkout.new, view: Views::Landing.new, context: Views::Context.new)
        @catalog = catalog
        @manifest = manifest
        @checkout = checkout
        @view = view
        @context = context
      end

      def call(path: APIDocs.publish_dir.join(Urls.file_path(Urls.root_url)))
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, @view.call(families:, context: @context).to_s)
        puts "✓ landing page → #{path}"
      end

      private

      # [Doc::FamilySection] in display order, with the gems sorted by name.
      def families
        @catalog.by_family.map { |family, gems|
          Doc::FamilySection.new(
            slug: family,
            name: FAMILY_NAMES.fetch(family, family),
            tagline: FAMILY_TAGLINES[family],
            gems: gems.sort_by(&:name).map { gem_row(it) }
          )
        }
      end

      # A gem's entry page is its overview page. A gem that failed to render has none, so its row
      # links to source instead.
      def gem_row(gem)
        entry_url = @manifest.entry_url(gem.name, gem.latest.label)
        Doc::GemRow.new(
          name: gem.name,
          href: entry_url || gem.github_url,
          documented: !entry_url.nil?,
          version_label: gem.latest.label,
          description: SourceTree.new(source: gem, path: @checkout.path_for(gem.repo, gem.latest.ref)).summary
        )
      end
    end
  end
end
