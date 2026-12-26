# frozen_string_literal: true

module APIDocs
  module Views
    # The page of a class or module (a Doc::Namespace), in the site's `content` style, with the
    # gem's sidebar beside it.
    class ObjectPage < View
      config.template = "object_page"

      # The id of each section's heading. The template gives the headings these ids, and the "On
      # this page" column links to them.
      SECTION_IDS = {
        children: "defined-under-namespace",
        constants: "constants",
        class_methods: "class-methods",
        instance_methods: "instance-methods"
      }.freeze

      expose :library
      expose :namespace

      expose :section_ids do
        SECTION_IDS
      end

      # The breadcrumb row: API / the gem.
      expose :breadcrumbs do |library:|
        Doc::Breadcrumb.trail(library:)
      end

      # The site's guide pages that name this class or module (see GuideLinks#for_page), for the
      # "See also" block under the description.
      expose :guide_links do |library:, namespace:, versions:, context:|
        context.guide_links.for_page(
          gem_name: library.gem_name, version: library.version,
          newest: versions.newest?(library.version), class_path: namespace.path
        )
      end

      expose :see_also_heading do
        SEE_ALSO_HEADING
      end

      # The "On this page" column: the "See also" block when the page has one, then each section
      # that the page has, with an entry for each constant and method under its section. This is the
      # order of the page.
      expose :headings do |guide_links, namespace:|
        [
          (SEE_ALSO_HEADING unless guide_links.empty?),
          (section(:children, "Defined under namespace") unless namespace.children.empty?),
          (section(:constants, "Constants", namespace.constants.map { member(it.name, it.name) }) unless namespace.constants.empty?),
          (section(:class_methods, "Class methods", namespace.class_methods.map { member(".#{it.name}", it.anchor) }) unless namespace.class_methods.empty?),
          (section(:instance_methods, "Instance methods", namespace.instance_methods.map { member("##{it.name}", it.anchor) }) unless namespace.instance_methods.empty?)
        ].compact
      end

      expose :page_title, layout: true do |library:, namespace:|
        "#{namespace.path} · #{library.gem_name}"
      end

      expose :theme, layout: true do |library:|
        library.theme
      end

      # The docstring's first sentence, else a plain line about the page.
      expose :description, layout: true do |library:, namespace:|
        namespace.summary || "API documentation for #{namespace.path} in #{library.gem_name} #{library.version}."
      end

      # This page in the newest version when it is there, else this page.
      expose :canonical_url, layout: true do |library:, namespace:, versions:|
        versions.canonical_url(current: library.version, page_path: namespace.path)
      end

      # The version picker's links (newest first), each to this page in that version when it has it.
      # `versions` is the gem's Doc::VersionMap.
      expose :version_links do |library:, namespace:, versions:|
        versions.links(current: library.version, page_path: namespace.path)
      end

      # The newest version, for the old-version banner; nil on the newest.
      expose :newer_version do |library:, namespace:, versions:|
        versions.newer_link(current: library.version, page_path: namespace.path)
      end

      private

      def section(key, text, children = [])
        Doc::Heading.new(text:, anchor: SECTION_IDS.fetch(key), children:)
      end

      def member(text, anchor)
        Doc::Heading.new(text:, anchor:, children: [])
      end
    end
  end
end
