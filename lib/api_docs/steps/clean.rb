# frozen_string_literal: true

require "fileutils"

module APIDocs
  module Steps
    # Removes everything the build produces: build/ and tmp/ (checkouts + the manifest).
    class Clean
      def initialize(root: APIDocs.root)
        @root = Pathname(root)
      end

      def call
        FileUtils.rm_rf(@root.join("build"))
        FileUtils.rm_rf(@root.join("tmp"))
      end
    end
  end
end
