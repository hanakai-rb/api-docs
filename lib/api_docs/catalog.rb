# frozen_string_literal: true

require "yaml"

module APIDocs
  # The gems the docs build, as GemSource values, and (optionally) the versions to build of each.
  #
  # The list of repos is the site's: the `projects.yml` in the site kit, in its order.
  # config/catalog.yml adds only what the site does not know: the version rules, and per-repo
  # additions (the rom monorepo split into several gems, a gem's own lib globs, README or version
  # rule). A repo the site does not list is not built.
  class Catalog
    CATALOG_FILE = APIDocs.root.join("config/catalog.yml")

    # The order of the families, the same as on the site.
    FAMILY_ORDER = GemSource::FAMILIES

    # `only` narrows the catalog to a subset of gem names for fast iteration: a comma-separated
    # string (as in GEMS=dry-inflector,hanami-router), an array of names, or nil for everything.
    def self.load(kit: SiteKit.new, path: CATALOG_FILE, only: nil)
      config = YAML.safe_load_file(path)
      rules = config.fetch("version_rules", {}).transform_values { VersionRule.parse(it) }
      additions = config.fetch("repos", nil) || {}
      repos = kit.repos

      stale = additions.keys - repos
      unless stale.empty?
        raise ArgumentError, "#{path} has additions for repos that the site does not list: #{stale.join(", ")}"
      end

      sources = repos.flat_map { |repo|
        additions.fetch(repo, [{}]).map { build_source(repo, it, rules) }
      }
      new(bind_leaders(sources, path)).select(only)
    end

    # Gives each gem that follows another (VersionRule::Follow) the leader's GemSource in place of
    # its name. This happens before `only` narrows the catalog, so a follower can find its leader's
    # versions when the leader is not being built.
    def self.bind_leaders(sources, path)
      by_name = sources.to_h { [it.name, it] }
      sources.map do |source|
        rule = source.version_rule
        next source unless rule.is_a?(VersionRule::Follow)

        leader = by_name[rule.leader]
        raise ArgumentError, "#{path}: #{source.name} follows #{rule.leader}, which the site does not list" unless leader
        if leader.version_rule.is_a?(VersionRule::Follow)
          raise ArgumentError, "#{path}: #{source.name} follows #{leader.name}, which has no version rule of its own; give #{leader.name} a `versions:` key"
        end

        source.with(version_rule: rule.with(leader:))
      end
    end
    private_class_method :bind_leaders

    # Attribute defaults live in GemSource#initialize; only pass what the addition specifies. The
    # version rule is the gem's own `versions`, else its family's default, else VersionRule.default.
    def self.build_source(repo, addition, rules)
      attrs = {name: addition["gem"] || repo.split("/").last, repo:}
      attrs[:lib_globs] = addition["lib"] if addition["lib"]
      attrs[:readme] = addition["readme"] if addition["readme"]
      source = GemSource.new(**attrs)

      rule = addition["versions"] ? VersionRule.parse(addition["versions"]) : rules[source.family]
      rule ? source.with(version_rule: rule) : source
    end
    private_class_method :build_source

    attr_reader :sources

    def initialize(sources)
      @sources = sources.freeze
    end

    # A new catalog containing only the named gems (nil/empty = everything).
    def select(names)
      names = names.split(",") if names.is_a?(String)
      names = Array(names).map(&:strip).reject(&:empty?)
      return self if names.empty?

      self.class.new(sources.select { names.include?(it.name) })
    end

    # A new catalog whose sources know the versions to build and the minors released (network: one
    # `git ls-remote` per repo; the resolver reads a repo shared across gems, like the rom monorepo,
    # once).
    def resolve_versions(resolver: VersionResolver.new)
      self.class.new(sources.map { source_with_versions(it, resolver) })
    end

    def by_family
      sources.group_by(&:family).sort_by { |family, _| FAMILY_ORDER.index(family) || 99 }
    end

    private

    def source_with_versions(source, resolver)
      resolution = resolver.call(source)
      source.with(versions: resolution.versions, released_minors: resolution.released_minors)
    end
  end
end
