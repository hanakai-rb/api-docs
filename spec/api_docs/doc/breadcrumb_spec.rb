# frozen_string_literal: true

RSpec.describe APIDocs::Doc::Breadcrumb do
  before(:context) { @library = FixtureGemHelpers.extract_fixture_gem }

  def parts(...) = described_class.trail(...).map { [it.label, it.url] }

  it "has API alone, linked to the docs index, for a gem's overview page" do
    expect(parts).to eq [["API", "/api"]]
  end

  it "has API and the gem, linked to its version's overview, for a namespace's page" do
    expect(parts(library: @library)).to eq [["API", "/api"], ["fixture_gem", "/api/fixture_gem/1.0"]]
  end
end
