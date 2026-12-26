# frozen_string_literal: true

module APIDocs
  # The docs URL scheme. The pages, the sidebar, cross-refs, the search indexes, the redirects and
  # the asset links all get their URLs here. Other code should not build a docs URL itself.
  #
  # Every URL starts with BASE_PATH: in production the main site proxies hanakai.org/api/* to the
  # docs site at the same path. The class methods give the site-wide URLs; an instance gives the
  # URLs of one gem version.
  #
  # A page's URL has no trailing slash and no ".html", as on the main site: "/api",
  # "/api/dry-types/1.9". The page for a URL is a file with the same path and ".html" added:
  # build/api.html and build/api/dry-types/1.9.html (see .file_path). Netlify serves that file at
  # the URL with no ".html", and redirects the URL with a slash to the URL without it (see
  # DEPLOY.md).
  #
  # The part of a namespace page's URL after the version is lowercase: "Dry::Types" →
  # "/api/dry-types/1.9/dry/types" (see .page_path). Netlify redirects a path with upper-case
  # letters to the same path in lowercase, so a mixed-case URL would always redirect.
  class Urls
    BASE_PATH = "/api"

    # Where the docs are served, for absolute URLs (canonical links, the sitemap). SITE_ORIGIN
    # changes it (see APIDocs.origin).
    DEFAULT_ORIGIN = "https://hanakai.org"

    # A URL that leaves the docs (it has a scheme, "https:" or "mailto:", or is protocol-relative,
    # "//…"), or an anchor on the same page ("#…"). The extractor leaves these links as they are,
    # and the link check does not follow them.
    OUTWARD = %r{\A(?:[a-z][a-z0-9+.-]*:|//|#)}i

    # One `href` or `src` attribute in HTML. The captures are the attribute name, then its value:
    # the second capture when double-quoted, the third when single-quoted. A pattern is enough here,
    # not a parser: our templates and Redcarpet quote every attribute and escape code samples, so a
    # quote in code does not look like an attribute.
    URL_ATTRIBUTE = /(?<=\s)(href|src)\s*=\s*(?:"([^"]*)"|'([^']*)')/

    # The landing page.
    def self.root_url = BASE_PATH

    # The file of the page at `url`, relative to the publish directory: "/api" → "api.html",
    # "/api/dry-types/1.9" → "api/dry-types/1.9.html". A URL that ends in ".html" is that
    # file. Do not use this for an asset: a version label has a dot, so a file extension does not
    # tell a page from an asset.
    def self.file_path(url)
      path = url.delete_prefix("/")
      path.end_with?(".html") ? path : "#{path}.html"
    end

    # A namespace's page, relative to its version's URL: "Dry::Types" → "dry/types". Two
    # namespaces whose paths differ only in case get the same page (PageWriter checks for this).
    def self.page_path(namespace_path) = namespace_path.gsub("::", "/").downcase

    # A file the build copies or compiles into assets/, by its published name (see AssetManifest):
    # "css/docs-<hash>.css" → "/api/assets/css/docs-<hash>.css".
    def self.asset_url(path) = "#{BASE_PATH}/assets/#{path}"

    # The docs' sitemap: newest versions only (see Steps::WriteSitemap).
    def self.sitemap_url = "#{BASE_PATH}/sitemap.xml"

    # A URL of ours ("/api/…") on an origin: "https://hanakai.org/api/…".
    def self.absolute(url, origin:) = "#{origin.delete_suffix("/")}#{url}"

    # The merged search index, across every gem.
    def self.search_index_url = "#{BASE_PATH}/search-index.json"

    # A gem with no version: a redirect to its newest version.
    def self.gem_url(gem_name) = "#{BASE_PATH}/#{gem_name}"

    # The URLs of one gem version. `label` is a minor ("1.9") or "latest".
    def self.for_version(gem_name, label) = new(base_url: "#{BASE_PATH}/#{gem_name}/#{label}")

    attr_reader :base_url

    # @param base_url [String] e.g. "/api/dry-inflector/1.3"
    def initialize(base_url:)
      @base_url = base_url
    end

    # The gem version's overview page (its entry page): the version's own URL. Its file is
    # "<base_url>.html", next to the directory that holds the version's other pages.
    def overview_url = base_url

    # A namespace's page: "Dry::Inflector" → "<base>/dry/inflector".
    def page_url(namespace_path) = "#{base_url}/#{self.class.page_path(namespace_path)}"

    # A method's anchor on its owner's page, with non-word characters hex-escaped so operator
    # methods ([]=, ==) form valid ids.
    def method_anchor(name, scope)
      "#{name}-#{scope}_method".gsub(/[^\w-]/) { format("%02x", it.ord) }
    end

    def method_url(namespace_path, name, scope)
      "#{page_url(namespace_path)}##{method_anchor(name, scope)}"
    end

    # A constant has no page of its own. Its URL is an anchor on its owner's page: the id in the
    # Constants section.
    def constant_url(namespace_path, name)
      "#{page_url(namespace_path)}##{name}"
    end

    def search_index_url
      "#{base_url}/search-index.json"
    end
  end
end
