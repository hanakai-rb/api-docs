# frozen_string_literal: true

require "fileutils"

module APIDocs
  module Steps
    # For each catalog gem: gets a checkout of each version, extracts its documentation, and writes
    # its pages into build/api/<gem>/<minor>/, with the overview at build/api/<gem>/<minor>.html.
    # Records each rendered gem version in the manifest, so that the landing and redirects steps can
    # link to the entry pages.
    #
    # The clones run in parallel first (they mostly wait on the network). Extraction stays serial,
    # because YARD's registry is process-global.
    #
    # Links between gems need every gem's pages before any gem is extracted, so a first pass parses
    # each gem's newest version into a PageIndex.
    #
    # All of a gem's versions are extracted before any page is written, so each page can link to the
    # same page in the gem's other versions (see Doc::VersionMap).
    #
    # With `prune_checkouts` (a full build, not one narrowed by `GEMS`), it first removes the
    # checkouts that no built version uses, so the cache of clones (in CI too) does not grow with
    # every new patch release.
    #
    # A gem that fails is reported and skipped, so that one broken gem does not stop the others
    # (about 45). With `strict` (from `STRICT`, set in CI), the step then fails when any gem failed.
    #
    # Only this step writes build/api/<gem>/<minor>/. It empties each version's directory before it
    # writes the pages, and it removes the directory of each gem and version that the catalog does
    # not build (any longer, or in a build narrowed by `GEMS`). So a local build does not keep
    # old pages, and the link check does not pass because of them.
    class RenderGems
      Failed = Class.new(StandardError)

      # Directories in build/api/ that another step writes.
      OTHER_OWNERS = %w[assets].freeze

      def initialize(
        catalog:,
        build_dir: APIDocs.build_dir,
        checkout: Checkout.new,
        page_writer: PageWriter.new,
        manifest_path: Manifest::DEFAULT_PATH,
        strict: APIDocs.flag?("STRICT"),
        prune_checkouts: false
      )
        @catalog = catalog
        @prune_checkouts = prune_checkouts
        @build_dir = Pathname(build_dir)
        @checkout = checkout
        @page_writer = page_writer
        @manifest_path = manifest_path
        @strict = strict
      end

      def call
        puts "Rendering #{@catalog.sources.size} gems"
        remove_unbuilt
        prune_checkouts if @prune_checkouts
        @checkout.prefetch(refs)

        index = page_index
        manifest = Manifest.new
        failures = []
        @catalog.sources.each do |source|
          render_gem(source, manifest, other_gems: index.without(source.name))
        rescue => e
          warn "  ✗ #{source.name} failed: #{e.message.lines.first&.strip}"
          FileUtils.rm_rf(@build_dir.join(source.name))
          failures << source.name
        end

        manifest.write(path: @manifest_path)
        report(failures)
      end

      private

      # Every [repo, ref] the catalog needs, in build order.
      def refs
        @catalog.sources.flat_map { |source| source.versions.map { [source.repo, it.ref] } }
      end

      # Removes the checkouts of versions that the catalog does not build. Only for a catalog of
      # every gem: a build narrowed by `GEMS` keeps the other gems' checkouts.
      def prune_checkouts
        removed = @checkout.prune(refs)
        puts "  removed #{removed.size} unused checkout(s): #{removed.join(", ")}" unless removed.empty?
      end

      # Removes build/api/<gem>/ for each gem that the catalog does not build, and the files of each
      # version that it does not build: build/api/<gem>/<minor>/ and the overview page next to it,
      # build/api/<gem>/<minor>.html.
      def remove_unbuilt
        return unless @build_dir.directory?

        built = @catalog.sources.to_h { [it.name, it.versions.map(&:label)] }
        @build_dir.children.select(&:directory?).each do |gem_dir|
          next if OTHER_OWNERS.include?(gem_dir.basename.to_s)

          labels = built[gem_dir.basename.to_s]
          stale = labels ? gem_dir.children.reject { labels.include?(it.basename.to_s.delete_suffix(".html")) } : [gem_dir]
          FileUtils.rm_rf(stale)
        end
      end

      # Every gem's pages in its newest version. A gem that fails here is left out; its render below
      # fails and reports it.
      def page_index
        PageIndex.new(@catalog.sources.filter_map { page_urls(it) }.to_h)
      end

      def page_urls(source)
        version = source.latest
        [source.name, Extractor.new(source:, version:).page_urls(@checkout.ensure(source.repo, version.ref))]
      rescue
        nil
      end

      def render_gem(source, manifest, other_gems:)
        libraries = source.versions.map { |version|
          Extractor.new(source:, version:, other_gems:).call(@checkout.ensure(source.repo, version.ref))
        }
        versions = Doc::VersionMap.for(libraries)

        libraries.each do |library|
          out_dir = @build_dir.join(source.name, library.version)
          FileUtils.rm_rf(out_dir)
          @page_writer.call(library, out_dir: out_dir.to_s, versions:)

          pages = library.namespaces.size + 1
          puts "  ✓ #{source.name} #{library.version} (#{pages} page#{"s" if pages != 1})"
        end
        # Only a gem with every version written goes in the manifest.
        libraries.each { manifest.record(it) }
      end

      def report(failures)
        return if failures.empty?

        warn "\n#{failures.size} gem(s) failed to render: #{failures.join(", ")}"
        raise Failed, "render had failures" if @strict
      end
    end
  end
end
