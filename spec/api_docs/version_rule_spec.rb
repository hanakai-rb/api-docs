# frozen_string_literal: true

RSpec.describe APIDocs::VersionRule do
  def versions(*strings) = strings.map { Gem::Version.new(it) }

  describe ".parse" do
    it "reads a minors rule" do
      expect(described_class.parse({"minors" => 3})).to eq described_class.new(kind: "minors", count: 3)
    end

    it "reads a majors rule" do
      expect(described_class.parse({"majors" => 2})).to eq described_class.new(kind: "majors", count: 2)
    end

    it "rejects an unknown kind" do
      expect { described_class.parse({"patches" => 2}) }.to raise_error(ArgumentError, /minors, majors/)
    end

    it "rejects more than one kind" do
      expect { described_class.parse({"minors" => 2, "majors" => 1}) }.to raise_error(ArgumentError)
    end

    it "rejects a count that is not a positive integer" do
      expect { described_class.parse({"minors" => 0}) }.to raise_error(ArgumentError, /positive integer/)
      expect { described_class.parse({"minors" => "3"}) }.to raise_error(ArgumentError, /positive integer/)
    end

    it "reads a floor beside a count" do
      expect(described_class.parse({"majors" => 2, "since" => "5.0"}))
        .to eq described_class.new(kind: "majors", count: 2, since: Gem::Version.new("5.0"))
    end

    it "rejects a floor that is not a quoted version" do
      expect { described_class.parse({"minors" => 3, "since" => 2.0}) }.to raise_error(ArgumentError, /quoted version/)
      expect { described_class.parse({"minors" => 3, "since" => "two"}) }.to raise_error(ArgumentError, /quoted version/)
    end

    it "rejects a floor with no count" do
      expect { described_class.parse({"since" => "2.0"}) }.to raise_error(ArgumentError, /minors, majors/)
    end

    it "reads a follow rule, which names the leader gem" do
      expect(described_class.parse({"follow" => "hanami"})).to eq described_class::Follow.new(leader: "hanami")
    end

    it "rejects a follow rule that names no gem, or that has other keys" do
      expect { described_class.parse({"follow" => ""}) }.to raise_error(ArgumentError, /names one gem/)
      expect { described_class.parse({"follow" => "hanami", "minors" => 3}) }.to raise_error(ArgumentError, /names one gem/)
    end
  end

  describe "#select" do
    let(:minors) { versions("1.3.5", "2.2.1", "2.3.2", "3.0.3", "3.1.0") }

    it "minors: N takes the newest N minors, across majors" do
      expect(described_class.new(kind: "minors", count: 3).select(minors)).to eq versions("2.3.2", "3.0.3", "3.1.0")
    end

    it "majors: N takes the newest minor of each of the newest N majors" do
      expect(described_class.new(kind: "majors", count: 2).select(minors)).to eq versions("2.3.2", "3.1.0")
    end

    it "takes what there is when there are fewer than N" do
      expect(described_class.new(kind: "majors", count: 5).select(versions("1.9.2"))).to eq versions("1.9.2")
    end

    it "since: builds nothing below the floor, whatever the count says" do
      rule = described_class.new(kind: "minors", count: 3, since: Gem::Version.new("3.0"))

      expect(rule.select(minors)).to eq versions("3.0.3", "3.1.0")
    end

    it "since: keeps the floor's major when a newer major ships" do
      rule = described_class.new(kind: "majors", count: 2, since: Gem::Version.new("5.0"))

      expect(rule.select(versions("4.2.1", "5.4.3"))).to eq versions("5.4.3")
      expect(rule.select(versions("4.2.1", "5.4.3", "6.0.0"))).to eq versions("5.4.3", "6.0.0")
    end

    it "since: chooses nothing when every minor is below the floor" do
      rule = described_class.new(kind: "minors", count: 3, since: Gem::Version.new("4.0"))

      expect(rule.select(minors)).to eq []
    end
  end

  it "defaults to the newest minor" do
    expect(described_class.default.select(versions("1.0.0", "1.1.0"))).to eq versions("1.1.0")
  end
end
