# frozen_string_literal: true

RSpec.describe APIDocs::Extractor::CodeBlocks do
  subject(:code_blocks) { described_class.new(default_language: "ruby") }

  def text(html) = html.chomp.gsub(/<[^>]+>/, "").then { CGI.unescapeHTML(it) }

  it "colors code with the classes that the site kit's content.css styles" do
    html = code_blocks.html("module Bookshelf\nend\n", "ruby")

    expect(html).to start_with %(<pre class="syntax-highlighting"><code><span class="source ruby">)
    expect(html).to include %(<span class="keyword control module ruby">module</span>)
    expect(text(html)).to eq "module Bookshelf\nend\n"
  end

  it "uses the default language for a block that names none" do
    expect(code_blocks.html("x = 1")).to include %(<span class="source ruby">)
    expect(described_class.new.html("x = 1")).to include %(<span class="text plain">)
  end

  it "leaves a block in an unknown or unsafe language uncolored, in the same frame" do
    expect(code_blocks.html("x", "klingon")).to include %(<pre class="syntax-highlighting"><code><span class="text plain">x)
    expect(code_blocks.html("x", "ruby`\n```")).to include %(<span class="text plain">x)
  end

  it "keeps code that holds fences and HTML intact and escaped" do
    code = "```\n<b>not bold</b>\n````\n"

    html = code_blocks.html(code, "text")
    expect(html).not_to include "<b>"
    expect(text(html)).to eq code
  end

  it "gives the last constant of a namespaced call its class, as the site does" do
    html = code_blocks.html("include Dry::Core::Equalizer(:x)", "ruby")

    expect(html).to include %(<span class="support class ruby">Equalizer</span>)
  end

  it "colors markdown code blocks through its Redcarpet renderer" do
    markdown = Redcarpet::Markdown.new(described_class::Renderer.new(code_blocks:), fenced_code_blocks: true)

    expect(markdown.render("Text.\n\n    x = 1\n")).to include %(<span class="source ruby">)
    expect(markdown.render("```yaml\na: 1\n```\n")).to include %(<span class="source yaml">)
  end
end
