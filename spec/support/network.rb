# frozen_string_literal: true

# Helpers for specs of network calls that fail.
module NetworkHelpers
  module_function

  # A NetworkRetry that records its pauses and does not wait.
  def no_wait(pauses: [])
    APIDocs::NetworkRetry.new(sleeper: ->(seconds) { pauses << seconds })
  end
end
