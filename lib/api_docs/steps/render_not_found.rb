# frozen_string_literal: true

module APIDocs
  module Steps
    # Writes build/404.html, at the root of the publish directory: Netlify serves the publish root's
    # 404.html, with a 404 status, for each path that has no file and matches no redirect. Behind
    # the main site's proxy of /api/*, that response (status and page) goes through unchanged (see
    # DEPLOY.md). All its URLs are root-relative, so it works at any path.
    class RenderNotFound
      def initialize(publish_dir: APIDocs.publish_dir, view: Views::NotFound.new, context: Views::Context.new)
        @publish_dir = Pathname(publish_dir)
        @view = view
        @context = context
      end

      def call
        path = @publish_dir.join("404.html")
        path.dirname.mkpath
        path.write(@view.call(context: @context).to_s)
        puts "✓ 404 page → #{path}"
      end
    end
  end
end
