# frozen_string_literal: true

require "webrick"

module APIDocs
  # A local web server for the built docs (`rake serve`). It serves the publish directory (build/),
  # so the docs are at /api, as in production. As Netlify does, it serves a page's file with ".html"
  # added: /api from api.html, and /api/dry-types/1.9 from api/dry-types/1.9.html.
  #
  # With `site_dir`, a static build of the main site (the site checkout's build/), it serves the
  # site at / and the docs at /api, as hanakai.org does. The links between the two then work, such
  # as the header's links and the search modal's "Search the guides" link.
  #
  # It does not apply `_redirects` or `_headers`, and it does not show the 404 page. A URL with a
  # trailing slash gets the page without one, with no redirect.
  class PreviewServer
    DEFAULT_PORT = 9090

    # @param dir [Pathname, String] the docs' publish directory
    # @param site_dir [Pathname, String, nil] a static build of the main site
    # @param port [Integer] 0 picks a free port
    def initialize(dir: APIDocs.publish_dir, site_dir: nil, port: DEFAULT_PORT, quiet: false)
      @dir = Pathname(dir)
      @site_dir = site_dir && Pathname(site_dir).expand_path
      @port = port
      @quiet = quiet
    end

    # The URL of the docs' landing page. The port is the real one, also when `port` was 0.
    def url = "http://localhost:#{server.config[:Port]}#{Urls.root_url}"

    # Serves until `stop` (or Ctrl-C, from `rake serve`).
    def call
      puts "Serving the docs at #{url}#{" and the site in #{@site_dir} at /" if @site_dir} (Ctrl-C stops)" unless @quiet
      server.start
    end

    def stop = server.shutdown

    private

    def server
      @server ||= begin
        raise ArgumentError, "there is no build in #{@dir}: run `rake build` first" unless @dir.join(Urls::BASE_PATH.delete_prefix("/")).directory?
        raise ArgumentError, "there is no site build in #{@site_dir}" if @site_dir && !@site_dir.directory?

        WEBrick::HTTPServer.new(Port: @port, BindAddress: "127.0.0.1", **log_options).tap do |server|
          server.mount("/", PrettyFiles, @site_dir.to_s) if @site_dir
          server.mount(@site_dir ? Urls::BASE_PATH : "/", PrettyFiles, @dir.to_s, @site_dir ? Urls::BASE_PATH : "")
        end
      end
    end

    def log_options
      return {} unless @quiet

      {Logger: WEBrick::Log.new(File::NULL), AccessLog: []}
    end

    # A file handler that serves /learn from learn.html, as Netlify does. Both builds have a file
    # for a page and a directory, with no index.html, for the pages below it: learn.html and learn/
    # in the site's build, api.html and api/ in ours.
    #
    # WEBrick takes the path that a handler is mounted at off the request's path. `prefix` puts it
    # back, so that the docs, mounted at /api, find their files under build/api/ and build/api.html.
    class PrettyFiles < WEBrick::HTTPServlet::FileHandler
      def initialize(server, root, prefix = "")
        super(server, root)
        @prefix = prefix
      end

      def service(req, res)
        path = "#{@prefix}#{req.path_info}"
        page = path.delete_suffix("/")
        req.path_info = (!page.empty? && File.file?(File.join(@root, "#{page}.html"))) ? "#{page}.html" : path
        super
      end
    end
  end
end
