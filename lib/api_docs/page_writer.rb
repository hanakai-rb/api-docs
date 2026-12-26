# frozen_string_literal: true

require "fileutils"
require "json"

module APIDocs
  # Writes one extracted Doc::Library to disk: the overview page (out_dir.html, next to out_dir, as
  # Urls.file_path gives for the overview URL), a page per namespace (at out_dir/<page path>.html,
  # with the lowercase path from Urls.page_path), and the search index the client-side sidebar
  # search reads.
  class PageWriter
    # @param context [Views::Context] gives the layout the site kit's header
    #   and footer
    def initialize(object_page: Views::ObjectPage.new, overview_page: Views::OverviewPage.new, context: Views::Context.new)
      @object_page = object_page
      @overview_page = overview_page
      @context = context
    end

    # @param versions [Doc::VersionMap] all built versions of the library's gem
    def call(library, out_dir:, versions:)
      check_unique_pages(library)
      FileUtils.mkdir_p(out_dir)
      File.write("#{out_dir}.html", @overview_page.call(library:, versions:, context: @context).to_s)

      library.namespaces.each do |namespace|
        path = File.join(out_dir, "#{Urls.page_path(namespace.path)}.html")
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, @object_page.call(library:, namespace:, versions:, context: @context).to_s)
      end

      File.write(
        File.join(out_dir, "search-index.json"),
        JSON.generate(library.search_entries.map { it.to_h.compact })
      )
    end

    private

    # Page paths are lowercase, so two namespaces whose paths differ only in case, such as
    # Dry::JSON and Dry::Json, would write the same file.
    def check_unique_pages(library)
      clashes = library.namespaces.group_by { Urls.page_path(it.path) }.values.select { it.size > 1 }
      return if clashes.empty?

      names = clashes.map { it.map(&:path).join(" and ") }.join("; ")
      raise ArgumentError, "#{library.gem_name} #{library.version}: these namespaces would share a page: #{names}"
    end
  end
end
