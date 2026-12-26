# frozen_string_literal: true

RSpec.describe APIDocs::NetworkRetry do
  let(:pauses) { [] }
  subject(:retries) { NetworkHelpers.no_wait(pauses:) }

  # A block that fails `failures` times, then returns "done".
  def flaky(failures, error: IOError)
    calls = 0
    -> {
      calls += 1
      raise error, "connection reset (call #{calls})" if calls <= failures

      "done"
    }
  end

  it "returns the block's value, with no pause, when the first call works" do
    expect(retries.call("GET /kit") { "done" }).to eq "done"
    expect(pauses).to be_empty
  end

  it "tries again after a failure, with a pause that grows each time" do
    result = nil
    expect { result = retries.call("GET /kit", &flaky(3)) }
      .to output(/GET \/kit failed \(connection reset \(call 1\)\); trying again in 1s/).to_stderr

    expect(result).to eq "done"
    expect(pauses).to eq [1, 2, 4]
  end

  it "raises the last error after three retries" do
    expect {
      expect { retries.call("GET /kit", &flaky(4)) }.to raise_error(IOError, /call 4/)
    }.to output.to_stderr
    expect(pauses).to eq [1, 2, 4]
  end

  it "does not try again on an error that it was not told to expect" do
    expect { retries.call("GET /kit", on: [IOError], &flaky(1, error: ArgumentError)) }.to raise_error(ArgumentError)
    expect(pauses).to be_empty
  end

  it "waits for real by default (the suite stops that)" do
    expect { described_class.new.call("GET /kit", &flaky(1)) }
      .to raise_error(/a spec tried to sleep/).and output.to_stderr
  end
end
