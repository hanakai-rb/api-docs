# frozen_string_literal: true

RSpec.describe APIDocs do
  describe ".flag?" do
    it "is false when the variable is unset, empty, or a false word" do
      expect(described_class.flag?("STRICT", env: {})).to be false
      ["", " ", "0", "false", "FALSE", "no", "off"].each do |value|
        expect(described_class.flag?("STRICT", env: {"STRICT" => value})).to be(false), value.inspect
      end
    end

    it "is true for any other value" do
      %w[1 true yes on].each do |value|
        expect(described_class.flag?("STRICT", env: {"STRICT" => value})).to be(true), value
      end
    end
  end
end
