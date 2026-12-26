# frozen_string_literal: true

module APIDocs
  # A gem to document: where its source is (a public GitHub repo, or a subdirectory of a monorepo),
  # its family, and the versions to build.
  #
  # `versions` and `released_minors` are empty until the catalog resolves them (see
  # Catalog#resolve_versions). `version_rule` decides which of the released minors become
  # `versions`.
  class GemSource < Data.define(:name, :repo, :family, :lib_globs, :readme, :version_rule, :versions, :released_minors)
    # A built version of a gem. `label` is what appears in the URL and the version switcher (a
    # MAJOR.MINOR series like "1.9", or "edge"); `ref` is the git ref (tag or branch) the docs are
    # built from.
    Version = Data.define(:label, :ref)

    # The gem families. Each name is also the stem of a theme class. A gem is in the family its name
    # starts with ("rom-sql" → rom). The GitHub org does not tell: the rom gems are in hanakai-rb.
    FAMILIES = %w[hanami dry rom].freeze

    # The family of a gem name: "hanami" or "hanami-view" → "hanami".
    def self.family_for(name)
      FAMILIES.find { name == it || name.start_with?("#{it}-") } or
        raise ArgumentError, "#{name}: no family; a gem name must start with #{FAMILIES.join(", ")}"
    end

    # @param family [String] one of FAMILIES; by default, from the name
    # @param versions [Array<Version>] the versions to build, oldest first
    # @param released_minors [Array<String>] every stable minor with a tag,
    #   built or not, oldest first (e.g. ["0.1", …, "3.1"])
    def initialize(
      name:, repo:, family: self.class.family_for(name), lib_globs: ["lib/**/*.rb"], readme: "README.md",
      version_rule: VersionRule.default, versions: [], released_minors: []
    )
      super
    end

    # e.g. "hanakai-rb" from "hanakai-rb/rom"
    def org = repo.split("/").first

    # e.g. "rom" from "hanakai-rb/rom"
    def repo_basename = repo.split("/").last

    # The <html> class the layout uses to pick this gem's accent colors.
    def theme = "theme-#{family}"

    def github_url = "https://github.com/#{repo}"

    # The version treated as "latest" for `/<gem>` redirects and the default landing-page link.
    # Stable minors sort above "edge".
    def latest
      versions.reject { it.label == "edge" }.last || versions.last
    end

    # Released minors that we do not build, oldest first.
    def unbuilt_minors
      released_minors - versions.map(&:label)
    end

    # The built version that stands in for an unbuilt minor: the next newer built one, or the newest
    # when none is newer.
    def nearest_built(minor)
      wanted = Gem::Version.new(minor)
      versions
        .reject { it.label == "edge" }
        .find { Gem::Version.new(it.label) > wanted } || latest
    end
  end
end
