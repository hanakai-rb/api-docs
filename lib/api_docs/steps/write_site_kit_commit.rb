# frozen_string_literal: true

module APIDocs
  module Steps
    # Writes build/api/site-kit.txt: the full SHA of the site kit's commit that the build used, on
    # one line. The site kit check (.github/workflows/site-kit-check.yml) reads it from the deployed
    # docs site, compares it with the head of the site's site-kit branch, and starts a build when
    # they differ.
    #
    # A local kit (SITE_KIT_DIR) has no commit. Then the step removes the file, so that the build
    # has no record of another kit.
    class WriteSiteKitCommit
      FILE = "site-kit.txt"

      def initialize(build_dir: APIDocs.build_dir, kit: SiteKit.new)
        @path = Pathname(build_dir).join(FILE)
        @kit = kit
      end

      def call
        commit = @kit.commit
        if commit
          @path.dirname.mkpath
          @path.write("#{commit}\n")
          puts "✓ #{FILE} (kit commit #{commit[0, 7]})"
        else
          @path.delete if @path.exist?
          puts "✓ no #{FILE}: the site kit is local, with no commit"
        end
      end
    end
  end
end
