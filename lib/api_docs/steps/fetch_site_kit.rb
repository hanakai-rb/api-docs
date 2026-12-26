# frozen_string_literal: true

require "fileutils"
require "find"
require "json"
require "tmpdir"

module APIDocs
  module Steps
    # Gets the site kit into tmp/site-kit/ (see SiteKit). The first step of the build: the layout,
    # the CSS, the assets and the catalog all read the kit.
    #
    # The site's CI commits the kit to the `site-kit` branch of the site's repo, one commit per kit
    # change. The kit comes from SITE_KIT_DIR (a local directory with a kit: a site checkout's
    # build, or a test kit) when that is set, else from a new shallow clone of SITE_KIT_BRANCH
    # (default `site-kit`) of SITE_KIT_REPO (default the site's repo on GitHub; a local path or a
    # `file://` URL works too).
    #
    # The kit must hold only regular files: the manifest, and the files that the manifest's `files`
    # lists, no more and no fewer. It must be within the limits, and the manifest must have a format
    # that this code knows. One change is made to the kit as it is written: the lines that run the
    # site's own Tailwind build (the manifest's `tailwind_build_lines`) are removed, so that only
    # the docs' `@import "tailwindcss"` and `@source` lines apply.
    #
    # A kit from the branch also gets the SHA of its commit, in the file SiteKit::COMMIT_FILE. A kit
    # from SITE_KIT_DIR has no commit, so it gets no such file.
    #
    # The new kit replaces the old one only when all of it was checked and written, so a fetch that
    # fails does not leave half a kit.
    class FetchSiteKit
      Error = Class.new(StandardError)

      # The kit formats this code knows. The site increments the format when a change to the kit
      # needs a change here.
      FORMATS = [1].freeze

      DEFAULT_REPO = "https://github.com/hanakai-rb/site.git"
      DEFAULT_BRANCH = "site-kit"

      # Limits far above a kit (today about 40 files and 0.5 MB), and far below anything that could
      # fill a disk or the memory.
      MAX_FILES = 1_000
      MAX_BYTES = 32 * 1024 * 1024

      # A path segment: letters, digits, "_", "." and "-", but not "." or "..".
      SEGMENT = /\A[\w.-]+\z/

      # The files of a kit (path → bytes), the kit's version, for the log, and the full SHA of the
      # kit's commit (nil for a local kit).
      Kit = Data.define(:files, :version, :commit)

      # A kit in a local directory.
      DirSource = Data.define(:dir) do
        def read
          raise Error, "cannot read the site kit in #{dir}: there is no such directory" unless File.directory?(dir)

          Kit.new(files: FetchSiteKit.read_files(dir, name: dir), version: "local kit", commit: nil)
        end

        def to_s = dir.to_s
      end

      # The kit's branch in a git repo: a new shallow clone on each build, in a temporary directory
      # under tmp/ that is removed afterwards. It does not use a cached clone, because the branch
      # moves.
      GitSource = Data.define(:repo, :branch, :checkout, :tmp_dir) do
        def initialize(repo:, branch:, checkout: Checkout.new, tmp_dir: APIDocs.root.join("tmp"))
          super
        end

        def read
          FileUtils.mkdir_p(tmp_dir)
          Dir.mktmpdir("site-kit-clone-", tmp_dir) do |dir|
            clone = File.join(dir, "kit")
            checkout.clone_branch(repo, branch, clone)
            commit, subject = checkout.last_commit(clone)
            files = FetchSiteKit.read_files(clone, name: to_s, skip: ".git")
            Kit.new(files:, version: %(kit commit #{commit[0, 7]} "#{subject}"), commit:)
          end
        rescue Error
          raise
        rescue => e
          # git's own reason ("fatal: Remote branch … not found"), not its warnings.
          reason = e.message.lines.grep(/\A(fatal|error):/).last || e.message.lines.last
          raise Error, "cannot clone the site kit from #{repo} (branch #{branch}): #{reason.to_s.strip}"
        end

        def to_s = "#{repo}##{branch}"
      end

      # The source that the environment names: SITE_KIT_DIR, else the branch SITE_KIT_BRANCH of
      # SITE_KIT_REPO.
      def self.source(env: ENV)
        dir = env["SITE_KIT_DIR"].to_s
        return DirSource.new(dir:) unless dir.empty?

        repo = env["SITE_KIT_REPO"].to_s
        branch = env["SITE_KIT_BRANCH"].to_s
        GitSource.new(repo: repo.empty? ? DEFAULT_REPO : repo, branch: branch.empty? ? DEFAULT_BRANCH : branch)
      end

      # Each file under `dir` (path → bytes), less the top-level `skip`. Every entry must be a
      # regular file or a directory (by lstat: git can hold a symlink), with a safe path, within
      # MAX_FILES and MAX_BYTES.
      def self.read_files(dir, name:, skip: nil)
        root = dir.to_s
        files = {}
        bytes = 0
        Find.find(root) do |full|
          next if full == root

          path = full.delete_prefix("#{root}/")
          Find.prune if path == skip
          stat = File.lstat(full)
          next if stat.directory?

          kind = stat.symlink? ? "a symlink" : stat.ftype
          raise Error, "the site kit at #{name} has #{path}, which is not a regular file (#{kind})" unless stat.file?
          raise Error, "the site kit at #{name} has more than #{MAX_FILES} files" if files.size >= MAX_FILES

          bytes += stat.size
          raise Error, "the site kit at #{name} is too large: more than #{MAX_BYTES / 1024 / 1024} MB" if bytes > MAX_BYTES

          files[check_path(path, what: "the site kit at #{name} has")] = File.binread(full)
        end
        files
      end

      # A kit path must stay inside the kit: relative, with no "." or "..".
      def self.check_path(path, what:)
        segments = path.is_a?(String) ? path.split("/", -1) : []
        safe = segments.any? && segments.all? { it.match?(SEGMENT) && !%w[. ..].include?(it) }
        raise Error, "#{what} an unsafe path: #{path.inspect}" unless safe

        path
      end

      def initialize(source: self.class.source, kit_dir: SiteKit::DEFAULT_DIR)
        @source = source
        @kit_dir = Pathname(kit_dir)
      end

      def call
        kit = @source.read
        manifest = manifest(kit.files)
        check_files(kit.files, manifest["files"])

        partial = Pathname("#{@kit_dir}.partial")
        FileUtils.rm_rf(partial)
        build_lines = manifest.fetch("tailwind_build_lines", {})
        kit.files.each { |path, data| write(partial.join(path), without_build_lines(path, data, build_lines[path])) }
        write(partial.join(SiteKit::COMMIT_FILE), "#{kit.commit}\n") if kit.commit
        FileUtils.rm_rf(@kit_dir)
        File.rename(partial, @kit_dir)

        # The kit's commit names the site commit that it came from, so a build log says which kit
        # the docs were built with.
        puts "✓ site kit (format #{manifest["format"]}, #{kit.version}, #{manifest["files"].size} files) " \
          "from #{@source} → #{@kit_dir}"
      ensure
        FileUtils.rm_rf(partial) if partial
      end

      private

      def manifest(files)
        data = files.fetch("manifest.json") { raise Error, "the site kit at #{@source} has no manifest.json" }
        manifest = JSON.parse(data)
        raise Error, "the site kit manifest at #{@source} is not a JSON object" unless manifest.is_a?(Hash)
        unless FORMATS.include?(manifest["format"])
          raise Error, "the site kit at #{@source} has format #{manifest["format"].inspect}; " \
            "this build knows format #{FORMATS.join(", ")}. Update the docs build for the new kit."
        end
        raise Error, "the site kit manifest at #{@source} has no list of files" unless manifest["files"].is_a?(Array)

        manifest
      rescue JSON::ParserError => e
        raise Error, "the site kit manifest at #{@source} is not valid JSON: #{e.message}"
      end

      # The kit's files must be the manifest's list and the manifest, each with a safe path.
      def check_files(files, listed)
        listed.each { self.class.check_path(it, what: "the site kit manifest at #{@source} lists") }
        extra = files.keys - listed - ["manifest.json"]
        missing = listed - files.keys
        raise Error, "the site kit at #{@source} has files that its manifest does not list: #{extra.join(", ")}" unless extra.empty?
        raise Error, "the site kit at #{@source} lacks files that its manifest lists: #{missing.join(", ")}" unless missing.empty?
      end

      # The file's contents, less the Tailwind build lines that the manifest lists for it. Each
      # listed line must be there: if it is not, the kit changed in a way this code does not know.
      def without_build_lines(path, data, build_lines)
        return data if build_lines.nil? || build_lines.empty?

        lines = data.dup.force_encoding(Encoding::UTF_8).lines
        build_lines.each do |build_line|
          index = lines.index { it.chomp == build_line }
          raise Error, "the site kit file #{path} has no line #{build_line.inspect}, which its manifest lists" unless index

          lines.delete_at(index)
        end
        lines.join
      end

      def write(path, data)
        FileUtils.mkdir_p(path.dirname)
        path.binwrite(data)
      end
    end
  end
end
