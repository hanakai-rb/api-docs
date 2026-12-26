# frozen_string_literal: true

require "json"

RSpec.describe APIDocs::GuideLinks do
  # An entry as guides.json has it. `api_version` is the version the site links at; by default, the
  # guide's own.
  def item(gem, url, family:, version:, newest:, api_version: version, class_path: nil, title: nil, guide: nil)
    title ||= url.split("/").last.capitalize
    {"gem" => gem, "class_path" => class_path, "title" => title, "guide" => guide || title,
     "url" => url, "family" => family, "version" => version, "newest" => newest, "api_version" => api_version}
  end

  def hanami(gem, path, version, api_version: version, class_path: nil, title: nil, guide: nil)
    item(gem, "/learn/hanami/v#{version}/#{path}", family: "hanami", version:, newest: version == "3.1", api_version:, class_path:, title:, guide:)
  end

  def own_guide(gem, title, versions)
    {
      "gem" => gem, "title" => title, "family" => "dry",
      "versions" => versions.map { {"version" => it, "url" => "/learn/dry/#{gem}/v#{it}", "newest" => it == versions.first, "api_version" => it} }
    }
  end

  let(:gem_guides) do
    [own_guide("dry-types", "Dry Types", %w[1.8 1.7]), own_guide("dry-operation", "Dry Operation", %w[1.2 1.1])]
  end

  let(:see_also) do
    [
      *%w[1.8 1.7].map { item("dry-types", "/learn/dry/dry-types/v#{it}", family: "dry", version: it, newest: it == "1.8", title: "Dry Types") },
      *%w[1.2 1.1].map { item("dry-operation", "/learn/dry/dry-operation/v#{it}", family: "dry", version: it, newest: it == "1.2", title: "Dry Operation") },
      *%w[2.3 3.0 3.1].map { hanami("dry-operation", "operations", it, api_version: "latest") },
      *%w[2.3 3.0 3.1].flat_map { [hanami("hanami-view", "views", it), hanami("hanami-view", "helpers", it)] },
      hanami("hanami-view", "views/parts", "3.1", class_path: "Hanami::View::Part", title: "Parts", guide: "Views"),
      item("rom-changeset", "/learn/rom/v5.0/changesets", family: "rom", version: "5.0", newest: true),
      item("rom-sql", "/learn/rom/v5.0/sql", family: "rom", version: "5.0", newest: true, api_version: "latest", title: "SQL")
    ]
  end

  let(:text_links) do
    [hanami("hanami-view", "views/templates", "3.1", class_path: "Hanami::View::Locals", title: "Templates", guide: "Views")]
  end

  subject(:guides) { described_class.new(see_also:, text_links:, gem_guides:) }

  def urls(**) = guides.for_page(**).map(&:url)

  describe "#for_page" do
    context "for a gem released with versioned guides (hanami-view)" do
      it "lists the guides of the same version on the overview" do
        expect(urls(gem_name: "hanami-view", version: "3.1", newest: true)).to eq %w[/learn/hanami/v3.1/views /learn/hanami/v3.1/helpers]
        expect(urls(gem_name: "hanami-view", version: "3.0", newest: false)).to eq %w[/learn/hanami/v3.0/views /learn/hanami/v3.0/helpers]
        expect(urls(gem_name: "hanami-view", version: "2.3", newest: false)).to eq %w[/learn/hanami/v2.3/views /learn/hanami/v2.3/helpers]
      end

      it "lists the newest guides on a version that no guide goes with" do
        expect(urls(gem_name: "hanami-view", version: "2.2", newest: false)).to eq %w[/learn/hanami/v3.1/views /learn/hanami/v3.1/helpers]
      end

      it "lists the guide pages that name a class, from the newest guides when its version has none" do
        expect(urls(gem_name: "hanami-view", version: "3.1", newest: true, class_path: "Hanami::View::Part")).to eq %w[/learn/hanami/v3.1/views/parts]
        expect(urls(gem_name: "hanami-view", version: "3.0", newest: false, class_path: "Hanami::View::Part")).to eq %w[/learn/hanami/v3.1/views/parts]
      end

      it "lists nothing for a class that no see_also item names (a text link is not a see_also item)" do
        expect(urls(gem_name: "hanami-view", version: "3.1", newest: true, class_path: "Hanami::View::Locals")).to eq []
        expect(urls(gem_name: "hanami-view", version: "3.1", newest: true, class_path: "Hanami::View")).to eq []
      end
    end

    context "for a gem with its own guide (dry-types)" do
      it "lists the guide of the same version" do
        expect(urls(gem_name: "dry-types", version: "1.8", newest: true)).to eq %w[/learn/dry/dry-types/v1.8]
      end

      it "lists the newest guide when the site has no guide for the version" do
        expect(urls(gem_name: "dry-types", version: "1.9", newest: true)).to eq %w[/learn/dry/dry-types/v1.8]
      end
    end

    context "for a gem that another family's guide names (dry-operation in the Hanami guides)" do
      it "lists its own guide first, then the newest Hanami guide, on its newest version" do
        expect(urls(gem_name: "dry-operation", version: "1.2", newest: true)).to eq %w[/learn/dry/dry-operation/v1.2 /learn/hanami/v3.1/operations]
      end

      it "leaves the Hanami guide off an older version, where its link does not go" do
        expect(urls(gem_name: "dry-operation", version: "1.1", newest: false)).to eq %w[/learn/dry/dry-operation/v1.1]
      end
    end

    it "gives each link the guide page's title and its guide's name" do
      link = guides.for_page(gem_name: "hanami-view", version: "3.1", newest: true, class_path: "Hanami::View::Part").first
      expect(link).to eq APIDocs::Doc::GuideLink.new(title: "Parts", guide: "Views", url: "/learn/hanami/v3.1/views/parts")
    end

    it "lists nothing for a gem that no guide names" do
      expect(urls(gem_name: "dry-inflector", version: "1.2", newest: true)).to eq []
      expect(described_class.none.for_page(gem_name: "hanami-view", version: "3.1", newest: true)).to eq []
    end
  end

  describe "#references" do
    def reference(gem, class_path = nil) = guides.references.find { it.gem == gem && it.class_path == class_path }

    it "holds the see_also items and the text links" do
      expect(guides.references.map(&:reference)).to include("hanami-view#Hanami::View::Part", "hanami-view#Hanami::View::Locals")
    end

    it "links each reference at the api_version that the kit gives, a minor" do
      expect(reference("hanami-view", "Hanami::View::Part").api_url).to eq "/api/hanami-view/3.1/hanami/view/part"
      expect(reference("rom-changeset").api_url).to eq "/api/rom-changeset/5.0"
      expect(reference("dry-types").api_url).to eq "/api/dry-types/1.8"
    end

    it "links each reference at the api_version that the kit gives, latest, also when the guide has a version" do
      expect(reference("rom-sql").api_url).to eq "/api/rom-sql/latest"
      expect(guides.references.select { it.gem == "dry-operation" && it.family == "hanami" }.map(&:api_url).uniq).to eq ["/api/dry-operation/latest"]
    end
  end

  describe ".parse" do
    let(:valid) { {"see_also" => see_also, "text_links" => text_links, "gem_guides" => gem_guides} }

    it "reads guides.json" do
      parsed = described_class.parse(JSON.generate(valid))
      expect(parsed.for_page(gem_name: "dry-types", version: "1.7", newest: false).map(&:url)).to eq %w[/learn/dry/dry-types/v1.7]
    end

    it "explains what is wrong with a file of another shape" do
      {
        "{" => /guides.json is not JSON/,
        "[]" => /expected an object, got Array/,
        JSON.generate(valid.except("text_links")) => /has no "text_links"/,
        JSON.generate(valid.merge("see_also" => {})) => /"see_also" is not a list/,
        JSON.generate(valid.merge("see_also" => ["x"])) => /see_also\[0\] is not an object/,
        JSON.generate(valid.merge("text_links" => [text_links.first.except("url")])) => /text_links\[0\] has no url/,
        JSON.generate(valid.merge("see_also" => [see_also.first.merge("url" => nil)])) => /see_also\[0\] has no text in url/,
        JSON.generate(valid.merge("gem_guides" => [gem_guides.first.except("versions")])) => /gem_guides\[0\] has no versions/,
        JSON.generate(valid.merge("gem_guides" => [gem_guides.first.except("title")])) => /gem_guides\[0\] has no title/,
        JSON.generate(valid.merge("see_also" => [see_also.first.except("api_version")])) => /see_also\[0\] has no api_version/,
        JSON.generate(valid.merge("text_links" => [text_links.first.merge("api_version" => nil)])) => /text_links\[0\] has no text in api_version/,
        JSON.generate(valid.merge("gem_guides" => [gem_guides.first.merge("versions" => [gem_guides.first["versions"].first.except("api_version")])])) =>
          /gem_guides\[0\]\.versions\[0\] has no api_version/
      }.each do |json, message|
        expect { described_class.parse(json) }.to raise_error(described_class::Malformed, message)
      end
    end
  end
end
