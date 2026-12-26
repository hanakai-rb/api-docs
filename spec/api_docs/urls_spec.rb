# frozen_string_literal: true

RSpec.describe APIDocs::Urls do
  describe "site-wide URLs" do
    it "puts every URL under the /api base path" do
      expect(described_class::BASE_PATH).to eq "/api"
      expect(described_class.root_url).to eq "/api"
      expect(described_class.asset_url("css/docs.css")).to eq "/api/assets/css/docs.css"
      expect(described_class.search_index_url).to eq "/api/search-index.json"
      expect(described_class.gem_url("dry-inflector")).to eq "/api/dry-inflector"
    end

    it "gives the URLs of a gem version" do
      expect(described_class.for_version("dry-inflector", "1.3").base_url).to eq "/api/dry-inflector/1.3"
      expect(described_class.for_version("dry-inflector", "latest").base_url).to eq "/api/dry-inflector/latest"
    end
  end

  describe ".file_path" do
    it "gives the file that serves a page's URL, relative to the publish directory" do
      expect(described_class.file_path("/api")).to eq "api.html"
      expect(described_class.file_path("/api/dry-inflector/1.3")).to eq "api/dry-inflector/1.3.html"
      expect(described_class.file_path("/api/dry-inflector/1.3/dry/inflector")).to eq "api/dry-inflector/1.3/dry/inflector.html"
    end
  end

  describe ".page_path" do
    it "gives a namespace's page path, in lowercase, relative to its version" do
      expect(described_class.page_path("Dry::Inflector")).to eq "dry/inflector"
    end
  end

  describe "the URLs of a gem version" do
    subject(:urls) { described_class.for_version("dry-inflector", "1.3") }

    it "serves the overview page at the version's own URL" do
      expect(urls.overview_url).to eq "/api/dry-inflector/1.3"
    end

    it "maps namespace paths to nested, lowercase pages" do
      expect(urls.page_url("Dry::Inflector")).to eq "/api/dry-inflector/1.3/dry/inflector"
    end

    describe "#method_anchor" do
      it "combines name and scope" do
        expect(urls.method_anchor("build", :class)).to eq "build-class_method"
        expect(urls.method_anchor("render", :instance)).to eq "render-instance_method"
      end

      it "hex-escapes non-word characters so operator methods form valid ids" do
        expect(urls.method_anchor("[]=", :instance)).to eq "5b5d3d-instance_method"
        expect(urls.method_anchor("==", :instance)).to eq "3d3d-instance_method"
        expect(urls.method_anchor("call!", :instance)).to eq "call21-instance_method"
      end
    end

    it "anchors methods on their owner's page" do
      expect(urls.method_url("Dry::Inflector", "camelize", :instance))
        .to eq "/api/dry-inflector/1.3/dry/inflector#camelize-instance_method"
    end

    it "anchors constants by bare name on their owner's page" do
      expect(urls.constant_url("Dry::Inflector", "VERSION"))
        .to eq "/api/dry-inflector/1.3/dry/inflector#VERSION"
    end

    it "locates the per-gem search index" do
      expect(urls.search_index_url).to eq "/api/dry-inflector/1.3/search-index.json"
    end
  end
end
