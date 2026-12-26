# frozen_string_literal: true

require "fileutils"
require "tmpdir"

# Helpers for specs that need the site kit: a small fixture kit under spec/fixtures/site_kit, so the
# suite needs neither the network nor a fetched kit in tmp/site-kit.
module SiteKitHelpers
  DIR = File.expand_path("../fixtures/site_kit", __dir__)

  module_function

  def fixture_kit = APIDocs::SiteKit.new(dir: DIR)

  # The published (hashed) name of each asset the templates name, as Steps::CompileAssets would
  # write them.
  ASSETS = {
    "css/docs.css" => "css/docs-0123456789ab.css",
    "js/site/app.js" => "js/site-0123456789ab/app.js",
    "js/search-core.js" => "js/search-core-0123456789ab.js",
    "js/docs-search.js" => "js/docs-search-0123456789ab.js",
    "js/global-search.js" => "js/global-search-0123456789ab.js",
    **%w[hanakai hanami dry rom].to_h { ["logos/#{it}.svg", "logos/#{it}-0123456789ab.svg"] }
  }.freeze

  def fixture_assets = APIDocs::AssetManifest.new(paths: ASSETS)

  # A view context whose layout embeds the fixture kit's header and footer and names the fixture
  # assets.
  def fixture_context = APIDocs::Views::Context.new(kit: fixture_kit, assets: fixture_assets)

  # The fixture kit as a kit from before the site published guides.json: a copy, in a temporary
  # directory, with no guides.json.
  def older_kit
    @older_kit ||= begin
      dir = Dir.mktmpdir("site-kit")
      FileUtils.cp_r("#{DIR}/.", dir)
      FileUtils.rm("#{dir}/guides.json")
      at_exit { FileUtils.rm_rf(dir) }
      APIDocs::SiteKit.new(dir:)
    end
  end

  # A view context with the older kit: no guide links on any page.
  def context_without_guides = APIDocs::Views::Context.new(kit: older_kit, assets: fixture_assets)
end
