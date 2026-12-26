# frozen_string_literal: true

require "zeitwerk"

# Every file this build reads (gem sources, templates, the site's header and footer) is UTF-8. Say
# so here, so the build does not depend on the locale of the shell that runs it.
Encoding.default_external = Encoding::UTF_8

# The Hanakai API docs generator. See ARCHITECTURE.md for the build pipeline; every class under
# lib/api_docs/ is autoloaded from here.
module APIDocs
  def self.root = @root ||= Pathname(File.expand_path("..", __dir__))

  # The directory Netlify publishes: `_redirects` sits at its root.
  def self.publish_dir = root.join("build")

  # Where the pages and assets go: under the publish directory at the URL base path (build/api/), so
  # a local preview of build/ has the same URLs as production.
  def self.build_dir = publish_dir.join(Urls::BASE_PATH.delete_prefix("/"))

  def self.templates_dir = root.join("templates")

  # The scheme and host the docs are served on, for absolute URLs (canonical links, the sitemap).
  # SITE_ORIGIN changes it, e.g. for a staging host.
  def self.origin = ENV.fetch("SITE_ORIGIN", Urls::DEFAULT_ORIGIN)

  # Is the environment variable `name` set to a true value? Unset, empty, "0", "false", "no" and
  # "off" are false (any case); any other value is true. So STRICT=0 turns strict mode off.
  def self.flag?(name, env: ENV) = !FALSE_VALUES.include?(env[name].to_s.strip.downcase)

  FALSE_VALUES = ["", "0", "false", "no", "off"].freeze

  def self.loader
    @loader ||= Zeitwerk::Loader.new.tap do |loader|
      loader.push_dir(File.expand_path(__dir__))
      loader.ignore(__FILE__)
      loader.inflector.inflect("api_docs" => "APIDocs", "github_urls" => "GitHubUrls")
    end
  end
end

APIDocs.loader.setup
