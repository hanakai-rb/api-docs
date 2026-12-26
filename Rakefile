# frozen_string_literal: true

require_relative "lib/api_docs"

desc "Build the docs into build/ (GEMS=gem1,gem2 builds only those gems)"
task :build do
  APIDocs::Build.new(only: ENV["GEMS"]).call
  puts "\n✓ build complete → #{APIDocs.publish_dir}"
end

desc "Serve build/ at http://localhost:9090/api (PORT changes the port; SITE_BUILD_DIR=../site/build also serves the site at /)"
task :serve do
  server = APIDocs::PreviewServer.new(site_dir: ENV["SITE_BUILD_DIR"], port: Integer(ENV.fetch("PORT", APIDocs::PreviewServer::DEFAULT_PORT)))
  trap("INT") { server.stop }
  server.call
end

desc "Fail on internal links in build/ with no file behind them (after `rake build`)"
task :link_check do
  APIDocs::Steps::CheckLinks.new.call
end

desc "Remove build/ and tmp/"
task :clean do
  APIDocs::Steps::Clean.new.call
end

task default: :build
