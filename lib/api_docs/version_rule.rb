# frozen_string_literal: true

module APIDocs
  # Which released minors of a gem to build. Set in config/catalog.yml (a default per family, an
  # optional override per gem):
  #
  #   minors: N      the newest N minors, across majors
  #                  (hanami 2.3, 3.0, 3.1)
  #   majors: N      the newest minor of each of the newest N majors
  #                  (dry-cli 1.4, 2.0)
  #   since: "X.Y"   with either of the above: a floor. No minor below it is
  #                  built, whatever the count says (rom `majors: 2, since:
  #                  "5.0"` builds 5.4 today, and 5.4 and 6.0 once 6.0 ships)
  #   follow: gem    the minors that another gem builds, where this gem has
  #                  them (see Follow)
  #
  # A rule only chooses; VersionResolver gives it the candidate minors (with 0.x already removed
  # when a gem has 1.x or later).
  class VersionRule < Data.define(:kind, :count, :since)
    KINDS = %w[minors majors].freeze

    # Build the minors that another gem (the leader) builds, where this gem has them. The hanami-*
    # gems follow `hanami`, so the docs show one set of versions across the framework.
    #
    # `leader` is the leader's name as parsed; the catalog replaces it with the leader's GemSource,
    # so the resolver can find the leader's versions even when the leader itself is not being built
    # (in a build narrowed by `GEMS`).
    Follow = Data.define(:leader)

    # The rule a gem gets when the catalog gives it none.
    def self.default = new(kind: "minors", count: 1)

    # From a catalog entry such as {"minors" => 3}, {"majors" => 2, "since" => "5.0"} or {"follow"
    # => "hanami"}.
    #
    # @return [VersionRule, Follow]
    def self.parse(config)
      raise ArgumentError, "version rule must be a mapping (e.g. `minors: 3`), got #{config.inspect}" unless config.is_a?(Hash)
      return parse_follow(config) if config.key?("follow")

      counts = config.except("since")
      unless counts.size == 1 && KINDS.include?(counts.keys.first)
        raise ArgumentError, "version rule must be one of #{KINDS.join(", ")} (e.g. `minors: 3`) or `follow`, got #{config.inspect}"
      end

      kind, count = counts.first
      raise ArgumentError, "#{kind} must be a positive integer, got #{count.inspect}" unless count.is_a?(Integer) && count.positive?

      new(kind:, count:, since: parse_since(config["since"]))
    end

    def self.parse_follow(config)
      leader = config["follow"]
      unless config.size == 1 && leader.is_a?(String) && !leader.empty?
        raise ArgumentError, "a follow rule names one gem and nothing else (e.g. `follow: hanami`), got #{config.inspect}"
      end

      Follow.new(leader:)
    end
    private_class_method :parse_follow

    # A floor is a quoted version: unquoted, YAML reads 2.0 as a float, and 2.10 as 2.1.
    def self.parse_since(since)
      return nil if since.nil?
      unless since.is_a?(String) && Gem::Version.correct?(since)
        raise ArgumentError, "since must be a quoted version (e.g. `since: \"2.0\"`), got #{since.inspect}"
      end

      Gem::Version.new(since)
    end
    private_class_method :parse_since

    def initialize(kind:, count:, since: nil)
      super
    end

    # @param minors [Array<Gem::Version>] one version per minor, oldest first
    # @return [Array<Gem::Version>] the chosen ones, oldest first; empty when
    #   every minor is below the floor
    def select(minors)
      minors = minors.select { it >= since } if since

      case kind
      when "minors" then minors.last(count)
      when "majors" then minors.group_by { it.segments.first }.values.map(&:last).last(count)
      end
    end
  end
end
