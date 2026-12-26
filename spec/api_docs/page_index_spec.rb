# frozen_string_literal: true

RSpec.describe APIDocs::PageIndex do
  subject(:index) do
    described_class.new(
      "rom" => {"ROM" => "/rom/5.4/ROM.html", "ROM::Relation" => "/rom/5.4/ROM/Relation.html", "Romulus" => "/rom/5.4/Romulus.html"},
      "rom-sql" => {"ROM::Relation" => "/rom-sql/3.7/ROM/Relation.html", "ROM::SQL" => "/rom-sql/3.7/ROM/SQL.html"},
      "dry-core" => {"Dry::Shared" => "/dry-core/1.2/Dry/Shared.html"},
      "dry-types" => {"Dry::Shared" => "/dry-types/1.9/Dry/Shared.html", "Dry::Types::Type" => "/dry-types/1.9/Dry/Types/Type.html"},
      "hanami" => {"Hanami::Action" => "/hanami/3.1/Hanami/Action.html", "Hanami::View::Part" => "/hanami/3.1/Hanami/View/Part.html"},
      "hanami-view" => {"Hanami::View::Part" => "/hanami-view/3.1/Hanami/View/Part.html"},
      "hanami-webconsole" => {"Hanami::Diagnostics" => "/hanami-webconsole/3.1/Hanami/Diagnostics.html", "Router" => "/hanami-webconsole/3.1/Router.html"},
      "hanami-router" => {"Hanami::Middleware::Error" => "/hanami-router/3.1/Hanami/Middleware/Error.html"},
      "hanami-utils" => {
        "Boolean" => "/hanami-utils/3.1/Boolean.html",
        "Hanami::Utils" => "/hanami-utils/3.1/Hanami/Utils.html",
        "Hanami::Middleware::Error" => "/hanami-utils/3.1/Hanami/Middleware/Error.html"
      }
    )
  end

  it "finds the page of a path that one gem owns by name" do
    expect(index.url_for("ROM::SQL")).to eq "/rom-sql/3.7/ROM/SQL.html"
    expect(index.url_for("::ROM::SQL")).to eq "/rom-sql/3.7/ROM/SQL.html"
    expect(index.url_for("Dry::Types::Type")).to eq "/dry-types/1.9/Dry/Types/Type.html"
    expect(index.url_for("Hanami::Utils")).to eq "/hanami-utils/3.1/Hanami/Utils.html"
  end

  it "lets a gem own a path under its name's shorter form" do
    expect(index.url_for("Hanami::Action")).to eq "/hanami/3.1/Hanami/Action.html"
  end

  it "links nothing for a path that no gem owns by name, even with a page" do
    expect(index.url_for("Boolean")).to be_nil
  end

  it "matches the name against whole namespaces, not a prefix of one" do
    expect(index.url_for("Romulus")).to be_nil
  end

  it "gives a path with pages in several gems to the gem whose name it best matches" do
    expect(index.url_for("ROM::Relation")).to eq "/rom/5.4/ROM/Relation.html"
  end

  it "gives a path that several gems own by name to the one that owns the longest leading namespace" do
    expect(index.url_for("Hanami::View::Part")).to eq "/hanami-view/3.1/Hanami/View/Part.html"
  end

  it "links a path outside every gem's name to the one gem with a page for it, when it is not top-level" do
    expect(index.url_for("Hanami::Diagnostics")).to eq "/hanami-webconsole/3.1/Hanami/Diagnostics.html"
  end

  it "never links a top-level path that no gem owns by name, even with a page in one gem" do
    expect(index.url_for("Boolean")).to be_nil
    expect(index.url_for("Router")).to be_nil
  end

  it "links nothing when several gems have a page for a path and no gem's name matches it" do
    expect(index.url_for("Dry::Shared")).to be_nil
    expect(index.url_for("Hanami::Middleware::Error")).to be_nil
  end

  it "leaves out one gem on request" do
    expect(index.without("rom").url_for("ROM")).to be_nil
    expect(index.without("rom-sql").url_for("ROM::SQL")).to be_nil
  end

  it "gives a path that one gem reopens to that gem when the gem that owns it is left out" do
    expect(index.without("rom").url_for("ROM::Relation")).to eq "/rom-sql/3.7/ROM/Relation.html"
  end

  it "is nil for a path with no page" do
    expect(index.url_for("Nope")).to be_nil
    expect(described_class.new.url_for("ROM")).to be_nil
  end
end
