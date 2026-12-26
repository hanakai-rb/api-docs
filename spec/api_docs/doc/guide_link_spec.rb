# frozen_string_literal: true

RSpec.describe APIDocs::Doc::GuideLink do
  it "names the guide when the link is to one of its pages" do
    expect(described_class.new(title: "Parts", guide: "Views", url: "/learn/hanami/v3.1/views/parts").names_guide?).to be true
  end

  it "does not name the guide when the link is to the guide itself" do
    expect(described_class.new(title: "Views", guide: "Views", url: "/learn/hanami/v3.1/views").names_guide?).to be false
  end
end
