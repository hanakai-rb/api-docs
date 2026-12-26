# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"

module APIDocs
  # The names of the published asset files. Each asset that the docs own or compile has a content
  # hash in its file name ("css/docs-3f9a1b2c4d5e.css"), so a browser or a CDN can keep it for ever:
  # a change gives a new name. Templates name an asset by its plain path ("css/docs.css"); this maps
  # that path to the published one. Steps::CompileAssets writes the map to tmp/assets.json, and the
  # views read it from there.
  #
  # The fonts are not in the map: the compiled CSS names them by relative URL, so they keep their
  # names (see Steps::WriteHostingFiles for their cache rule).
  class AssetManifest
    DEFAULT_PATH = APIDocs.root.join("tmp/assets.json")

    # Hex characters of the SHA-256 digest that go in a file name.
    HASH_LENGTH = 12

    Missing = Class.new(StandardError)

    # "css/docs.css" and its content → "css/docs-<hash>.css".
    def self.fingerprint(path, content)
      ext = File.extname(path)
      "#{path.delete_suffix(ext)}-#{digest(content)}#{ext}"
    end

    # A short content hash: of one string, or of every file under a directory (their paths and
    # contents, in a stable order).
    def self.digest(content) = Digest::SHA256.hexdigest(content)[0, HASH_LENGTH]

    def self.dir_digest(dir)
      dir = Pathname(dir)
      files = dir.glob("**/*").select(&:file?).sort
      digest(files.map { "#{it.relative_path_from(dir)}\0#{it.binread}" }.join("\0"))
    end

    # @param path [Pathname] the map on disk, read on first use
    # @param paths [Hash{String => String}, nil] the map itself (for specs);
    #   when given, nothing is read from disk
    def initialize(path: DEFAULT_PATH, paths: nil)
      @path = Pathname(path)
      @paths = paths
    end

    # The published path of an asset: "css/docs.css" → "css/docs-<hash>.css".
    def [](name)
      paths.fetch(name) { raise Missing, "No asset #{name.inspect} in #{@path}" }
    end

    # @param paths [Hash{String => String}] plain path => published path
    def write(paths)
      FileUtils.mkdir_p(@path.dirname)
      @path.write(JSON.pretty_generate(paths.sort.to_h))
      @paths = paths
    end

    private

    def paths
      @paths ||= JSON.parse(@path.read)
    rescue Errno::ENOENT
      raise Missing, "#{@path} is missing. Build first: `rake build`."
    end
  end
end
