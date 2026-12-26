# frozen_string_literal: true

require "tmpdir"

RSpec.describe APIDocs::Steps::CompileAssets do
  def hashed(name, content) = APIDocs::AssetManifest.fingerprint(name, content)

  around do |example|
    Dir.mktmpdir do |dir|
      @root = Pathname(dir)
      example.run
    end
  end

  let(:root) { @root }
  let(:assets) { root.join("assets") }
  let(:build) { root.join("build/api") }
  let(:out) { build.join("assets") }
  let(:manifest) { APIDocs::AssetManifest.new(path: root.join("tmp/assets.json")) }
  let(:kit) { SiteKitHelpers.fixture_kit }

  before do
    FileUtils.mkdir_p([assets.join("js"), assets.join("css")])
    assets.join("js/docs-search.js").write("// ours\n")
    assets.join("css/docs.css").write(%(@import "tailwindcss";\n.hk-test { color: red; }\n))
    FileUtils.mkdir_p(build.join("assets/js/site"))
    build.join("assets/js/site/chunk-OLD.js").write("")
  end

  def compile
    step = described_class.new(build_dir: build, assets_dir: assets, kit:, manifest:)
    expect { step.call }.to output(/tailwindcss/).to_stdout
  end

  it "writes our JS and the kit's logos under names that hold a content hash" do
    compile

    js = hashed("js/docs-search.js", "// ours\n")
    expect(js).to match %r{\Ajs/docs-search-\h{12}\.js\z}
    expect(out.join(js).read).to eq "// ours\n"
    expect(out.join("js/docs-search.js")).not_to exist

    logo = hashed("logos/hanakai.svg", kit.path("logos/hanakai.svg").binread)
    expect(out.join(logo)).to be_file
    expect(manifest["logos/hanakai.svg"]).to eq logo
    expect(manifest["js/docs-search.js"]).to eq js
  end

  it "compiles our CSS into css/, next to the fonts, under a hashed name" do
    compile

    css = manifest["css/docs.css"]
    expect(css).to match %r{\Acss/docs-\h{12}\.css\z}
    expect(out.join(css).read).to include ".hk-test{color:red}"
    expect(out.join("css/docs.css")).not_to exist
    expect(out.join("fonts/test-sans/test-sans-regular.woff2")).to be_file
  end

  it "keeps the names of the kit's JS files, and puts the directory's hash in its name" do
    compile

    app = manifest["js/site/app.js"]
    expect(app).to match %r{\Ajs/site-\h{12}/app\.js\z}
    dir = out.join(File.dirname(app))
    expect(dir.join("app.js")).to be_file
    expect(dir.join("chunk-TEST1234.js")).to be_file
    expect(out.join("js/site")).not_to exist
  end

  it "gives the kit's JS directory a new name when any of its files changes" do
    kit_dir = root.join("kit")
    FileUtils.cp_r(SiteKitHelpers::DIR, kit_dir)
    before = APIDocs::AssetManifest.dir_digest(kit_dir.join("js"))
    kit_dir.join("js/chunk-TEST1234.js").write("// changed\n")

    expect(APIDocs::AssetManifest.dir_digest(kit_dir.join("js"))).not_to eq before
  end
end
