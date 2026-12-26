# frozen_string_literal: true

require_relative "../lib/api_docs"

Dir[File.expand_path("support/**/*.rb", __dir__)].each { require it }

RSpec.configure do |config|
  config.disable_monkey_patching!

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  # The suite never waits: a spec that reaches a real NetworkRetry pause fails here. Specs of
  # failing network calls pass NetworkHelpers.no_wait.
  config.before do
    allow(Kernel).to receive(:sleep) { raise "a spec tried to sleep; pass NetworkHelpers.no_wait" }
  end

  config.order = :random
  Kernel.srand config.seed
end
