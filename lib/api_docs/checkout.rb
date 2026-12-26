# frozen_string_literal: true

require "fileutils"
require "open3"

module APIDocs
  # Clones the gems' public GitHub repos into tmp/checkouts. It does not read or change a
  # developer's local copies of the repos, so it works the same locally and in CI. A clone that
  # fails is tried again (see NetworkRetry).
  class Checkout
    DEFAULT_DIR = APIDocs.root.join("tmp/checkouts")

    attr_reader :dir

    # @param retries [NetworkRetry] for each clone that #ensure makes
    def initialize(dir: DEFAULT_DIR, retries: NetworkRetry.new)
      @dir = Pathname(dir)
      @retries = retries
    end

    # Where a clone of repo@ref lives (or will live) on disk.
    def path_for(repo, ref)
      dir.join("#{repo.tr("/", "-")}@#{ref}")
    end

    # Clones repo@ref, unless a clone of it is already on disk, and returns its path as a String.
    def ensure(repo, ref)
      dest = path_for(repo, ref)
      return dest.to_s if cloned?(dest)

      puts "  cloning #{repo} @ #{ref}"
      @retries.call("git clone #{repo} @ #{ref}") { clone(repo, ref, dest) }
      dest.to_s
    end

    # Clone many repo@ref pairs at once, `threads` at a time (a clone is mostly waiting on the
    # network). Silent, and a failed clone is skipped (not retried here): #ensure tries it again
    # later, in build order, with retries, and reports the error for its gem. So the log is the
    # same, whatever order the clones finish in.
    #
    # @param refs [Array<Array(String, String)>] [repo, ref] pairs
    def prefetch(refs, threads: 8)
      queue = Queue.new
      refs.uniq.reject { cloned?(path_for(*it)) }.each { queue << it }
      queue.close

      Array.new(threads) {
        Thread.new do
          while (pair = queue.pop)
            try_clone(*pair)
          end
        end
      }.each(&:join)
    end

    # Removes every checkout (and half-made clone) that is not one of `refs`: the cache of clones
    # keeps only what the build uses, so an old patch tag does not stay in it for ever.
    #
    # @param refs [Array<Array(String, String)>] [repo, ref] pairs to keep
    # @return [Array<String>] the names of the removed directories
    def prune(refs)
      return [] unless dir.directory?

      keep = refs.map { path_for(*it) }
      stale = dir.children.reject { keep.include?(it) }
      FileUtils.rm_rf(stale)
      stale.map { it.basename.to_s }.sort
    end

    # A new shallow clone of one branch of a git repo (a URL, or a local path) at `dest`, with
    # retries. Not cached: it is for a branch that moves, such as the site kit's (see
    # Steps::FetchSiteKit).
    def clone_branch(url, branch, dest)
      @retries.call("git clone #{url} @ #{branch}") do
        FileUtils.rm_rf(dest)
        git_clone(url, branch, dest)
      end
    end

    # The full SHA and the subject of the last commit in the clone at `dir`.
    # @return [Array(String, String)]
    def last_commit(dir)
      run!("git", "-C", dir.to_s, "log", "-1", "--format=%H%x09%s").chomp.split("\t", 2)
    end

    private

    def cloned?(dest) = dest.join(".git").directory?

    def git_clone(url, ref, dest)
      run!("git", *NetworkRetry::GIT_OPTIONS, "clone", "--depth", "1", "--single-branch", "--branch", ref, url, dest.to_s)
    end

    # Clone beside the destination, then move it into place, so a clone that stops halfway never
    # looks like a finished one.
    def clone(repo, ref, dest)
      partial = Pathname("#{dest}.partial")
      FileUtils.mkdir_p(dir)
      FileUtils.rm_rf([dest, partial])
      git_clone("https://github.com/#{repo}", ref, partial)
      File.rename(partial, dest)
    end

    def try_clone(repo, ref)
      clone(repo, ref, path_for(repo, ref))
    rescue
      nil
    end

    def run!(*cmd)
      out, status = Open3.capture2e(*cmd)
      raise "command failed (#{cmd.join(" ")}):\n#{out}" unless status.success?

      out
    end
  end
end
