# frozen_string_literal: true

module APIDocs
  # URLs into one repo on GitHub at one git ref (the tag a version is built from). Paths are
  # relative to the repo root, so a monorepo gem's paths carry their subdirectory
  # ("core/lib/rom.rb").
  GitHubUrls = Data.define(:repo, :ref) do
    # A file (or directory) page, optionally at a line: ".../blob/v1.0.0/lib/x.rb#L12".
    def blob(path, line: nil)
      "https://github.com/#{repo}/blob/#{ref}/#{path}#{"#L#{line}" if line}"
    end

    # A directory listing: ".../tree/v1.0.0/core". The repo root when path is blank or ".".
    def tree(path = ".")
      path = "" if path == "."
      "https://github.com/#{repo}/tree/#{ref}/#{path}".delete_suffix("/")
    end

    # The file's raw bytes, for images: blob URLs serve an HTML page, not the image.
    def raw(path)
      "https://raw.githubusercontent.com/#{repo}/#{ref}/#{path}"
    end
  end
end
