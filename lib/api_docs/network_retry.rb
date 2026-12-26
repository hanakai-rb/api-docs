# frozen_string_literal: true

module APIDocs
  # Runs a network call again when it fails: a short network fault (a reset connection, a GitHub or
  # CDN hiccup) must not fail a whole build. The build makes two kinds of network call, and each
  # goes through here: `git ls-remote` (VersionResolver) and `git clone` (Checkout: the gems' tags,
  # and the site kit's branch for Steps::FetchSiteKit).
  #
  # After a failure it waits, then tries again, once per pause: so up to three retries, with a pause
  # that grows each time. When the last try fails too, that error goes up to the caller.
  class NetworkRetry
    # Seconds to wait before each retry.
    PAUSES = [1, 2, 4].freeze

    # Options for each `git` network command: a transfer slower than 1 KB/s for 30 seconds fails, so
    # a stalled connection becomes a failure to try again, not a build that hangs.
    GIT_OPTIONS = ["-c", "http.lowSpeedLimit=1000", "-c", "http.lowSpeedTime=30"].freeze

    # @param pauses [Array<Numeric>] one per retry
    # @param sleeper [#call] waits the given seconds (specs pass one that
    #   does not)
    def initialize(pauses: PAUSES, sleeper: ->(seconds) { Kernel.sleep(seconds) })
      @pauses = pauses
      @sleeper = sleeper
    end

    # Calls the block, and again after each failure (an error of a class in `on`) while pauses are
    # left. Returns the block's value.
    #
    # @param what [String] the call, for the warning ("git clone rom-rb/rom")
    def call(what, on: [StandardError])
      @pauses.each do |pause|
        return yield
      rescue *on => e
        warn "  ! #{what} failed (#{e.message.lines.first&.strip}); trying again in #{pause}s"
        @sleeper.call(pause)
      end
      yield
    end
  end
end
