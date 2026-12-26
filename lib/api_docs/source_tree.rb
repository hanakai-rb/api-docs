# frozen_string_literal: true

require "json"

module APIDocs
  # One gem inside a checkout: where the gem is in the clone (the repo root, or a monorepo
  # subdirectory such as rom's "core"), and the files other than its code that the docs use: the
  # README and the gemspec.
  class SourceTree
    # Run in a child process by #gemspec: prints the fields we use as JSON.
    READ_GEMSPEC = <<~RUBY
      require "json"
      spec = Gem::Specification.load(ARGV.fetch(0))
      print JSON.generate(spec ? {name: spec.name, summary: spec.summary} : {})
    RUBY

    attr_reader :source, :path

    # @param source [GemSource]
    # @param path [String, Pathname] the checkout's root directory
    def initialize(source:, path:)
      @source = source
      @path = Pathname(path)
    end

    # The gem's directory, relative to the repo root, derived from the lib glob: "lib/**/*.rb" →
    # ".", "core/lib/**/*.rb" → "core".
    def gem_dir
      dir = source.lib_globs.first[%r{\A(.*)/lib/}, 1]
      dir.to_s.empty? ? "." : dir
    end

    # The README's text, or nil when the gem has none.
    def readme
      file = path.join(source.readme)
      file.read if file.file?
    end

    # The README's directory relative to the repo root: its relative links resolve from here.
    def readme_dir = File.dirname(source.readme)

    # The gemspec's one-line summary, or nil.
    def summary = gemspec["summary"]

    # The name the gem is published under (rom's core gem is "rom-core").
    def published_name = gemspec["name"] || source.name

    private

    # Reads the gemspec in a separate Ruby process. A gemspec is code: most put their own lib/ on
    # $LOAD_PATH and require their version file, which in this process would shadow the gems the
    # build itself runs on (the hanami-view checkout over the hanami-view that renders our pages).
    #
    # {} when there is no gemspec or it fails to load: the docs can be built without it.
    def gemspec
      @gemspec ||= begin
        file = Dir.glob(path.join(gem_dir, "*.gemspec").to_s).first
        file ? read_gemspec(file) : {}
      end
    end

    def read_gemspec(file)
      out = IO.popen(
        [RbConfig.ruby, "-e", READ_GEMSPEC, File.basename(file)],
        chdir: File.dirname(file), err: File::NULL, &:read
      )
      JSON.parse(out)
    rescue JSON::ParserError, SystemCallError
      {}
    end
  end
end
