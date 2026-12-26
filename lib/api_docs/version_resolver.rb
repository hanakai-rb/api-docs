# frozen_string_literal: true

require "open3"

module APIDocs
  # Decides which versions of a gem to document, from the tags on its public GitHub remote:
  #
  # 1. Each stable minor is represented by its newest patch tag.
  # 2. 0.x minors drop out when the gem has a 1.x or later. A gem with only 0.x releases builds its
  #    newest 0.x minor.
  # 3. The gem's VersionRule picks from what is left. A gem that follows another
  #    (VersionRule::Follow) builds the minors its leader builds, where it has them.
  #
  # A gem always builds something: when its rule leaves nothing (every minor is below the floor, or
  # it shares no minor with its leader), it builds its newest minor, with a warning.
  #
  # A gem with only prereleases builds its newest tag (with a warning).
  #
  # Tags are read once per repo (`git ls-remote`, tried again on a failure: see NetworkRetry), so
  # the gems of the rom monorepo share one call.
  class VersionResolver
    # What the resolver found for one gem.
    #
    # `versions` are the versions to build, oldest first (GemSource#latest depends on that order).
    # `released_minors` are the labels of every stable minor that has a tag, oldest first, so the
    # redirects step can send the unbuilt ones somewhere without asking git again.
    Resolution = Data.define(:versions, :released_minors)

    # A parsed Gem::Version, to compare, and the tag it came from, to clone.
    TaggedVersion = Data.define(:version, :tag)

    # @param retries [NetworkRetry] for `git ls-remote`
    def initialize(retries: NetworkRetry.new)
      @retries = retries
      @tags = {}
    end

    # @return [Resolution]
    def call(gem_source)
      tags = @tags[gem_source.repo] ||= remote_tags(gem_source.github_url)
      raise "No tags found for #{gem_source.repo}" if tags.empty?

      parsed = tags.filter_map { parse_version(it) }
      minors = newest_patch_per_minor(parsed.reject { it.version.prerelease? })

      if minors.empty?
        # A gem with only prereleases (e.g. an alpha) builds its newest tag.
        newest = parsed.max_by(&:version)
        warn "  ! #{gem_source.repo}: no stable release; building prerelease #{newest.tag}"
        return Resolution.new(versions: [version_for(newest)], released_minors: [])
      end

      Resolution.new(
        versions: select(minors, gem_source).map { version_for(it) },
        released_minors: minors.map { minor_label(it.version) }
      )
    end

    private

    # One TaggedVersion per MAJOR.MINOR, at its newest patch, oldest first.
    def newest_patch_per_minor(stable)
      stable
        .group_by { minor_label(it.version) }
        .values
        .map { |group| group.max_by(&:version) }
        .sort_by(&:version)
    end

    def select(minors, gem_source)
      rule = gem_source.version_rule
      chosen = rule.is_a?(VersionRule::Follow) ? following(minors, rule.leader) : ruled(minors, rule)
      return chosen unless chosen.empty?

      warn "  ! #{gem_source.name}: its version rule matches no release; building #{minors.last.tag}"
      [minors.last]
    end

    # The minors the rule picks, with 0.x left out when there is a 1.x or later. A gem with only 0.x
    # releases builds its newest minor.
    def ruled(minors, rule)
      candidates = minors.reject { it.version.segments.first.zero? }
      return [minors.last] if candidates.empty?

      picked = rule.select(candidates.map(&:version))
      candidates.select { picked.include?(it.version) }
    end

    # The minors that the leader builds, where this gem has them.
    def following(minors, leader)
      labels = call(leader).versions.map(&:label)
      minors.select { labels.include?(minor_label(it.version)) }
    end

    def parse_version(tag)
      raw = tag.sub(/\Av/, "")
      return nil unless Gem::Version.correct?(raw)

      TaggedVersion.new(version: Gem::Version.new(raw), tag:)
    end

    def version_for(tagged)
      GemSource::Version.new(label: minor_label(tagged.version), ref: tagged.tag)
    end

    # "1.9" from 1.9.1, "3.0" from 3.0.0
    def minor_label(version)
      version.release.segments.first(2).join(".")
    end

    def remote_tags(url)
      listing = @retries.call("git ls-remote #{url}") do
        out, err, status = Open3.capture3("git", *NetworkRetry::GIT_OPTIONS, "ls-remote", "--tags", "--refs", url)
        raise "git ls-remote failed for #{url}: #{err}" unless status.success?

        out
      end
      listing.lines.map { |line| line.split("\t").last.strip.sub(%r{\Arefs/tags/}, "") }
    end
  end
end
