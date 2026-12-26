# frozen_string_literal: true

RSpec.describe APIDocs::Extractor::Docstrings do
  subject(:docstrings) { described_class.new(resolve_ref: ->(ref) { "/api/fixture_gem/1.0/widget" if ref == "Widget" }) }

  let(:text) { "See [the guide](/gems/dry-monads), [monads](dry-monads), [Ruby](https://ruby-lang.org), [below](#below) and {Widget}." }

  describe "#html" do
    it "keeps outward links, anchors and resolved refs, and renders a docstring's own local links as text" do
      expect(docstrings.html(text)).to eq <<~HTML
        <p>See the guide, monads, <a href="https://ruby-lang.org">Ruby</a>, <a href="#below">below</a> and <a href="/api/fixture_gem/1.0/widget"><code>Widget</code></a>.</p>
      HTML
    end
  end

  describe "braces in code" do
    # The code's text, without the color spans.
    def code_text(html) = CGI.unescapeHTML(html.gsub(/<(?!\/?(?:pre|code|p)\b)[^>]*>/, ""))

    it "keeps them in an indented code block, next to a {Ref} in prose" do
      html = docstrings.html("Takes a {Widget}:\n\n    h = {a: 1}\n    [1].map {|x| x + 1}\n    {Widget}\n")

      expect(html).to include %(<p>Takes a <a href="/api/fixture_gem/1.0/widget"><code>Widget</code></a>:</p>)
      expect(code_text(html)).to include "<code>h = {a: 1}\n[1].map {|x| x + 1}\n{Widget}\n</code>"
      expect(html.scan("<a ").size).to eq 1
    end

    it "keeps them in a fenced code block" do
      html = docstrings.html("See {Widget}.\n\n```ruby\nx = {b: 2} # {Widget}\n```\n")

      expect(code_text(html)).to include "<code>x = {b: 2} # {Widget}\n</code>"
      expect(html.scan("<a ").size).to eq 1
    end

    it "keeps them in a code span, and escapes the code" do
      html = docstrings.html("Pass `{a: 1}` or `{Widget}` or `{x => \"<y>\"}` to {Widget}.")

      expect(html).to eq <<~HTML
        <p>Pass <code>{a: 1}</code> or <code>{Widget}</code> or <code>{x =&gt; &quot;&lt;y&gt;&quot;}</code> to <a href="/api/fixture_gem/1.0/widget"><code>Widget</code></a>.</p>
      HTML
    end

    it "keeps them in code in a tag's text and a snippet" do
      expect(docstrings.inline_html("a `{a: 1}` hash for {Widget}")).to eq %(a <code>{a: 1}</code> hash for <a href="/api/fixture_gem/1.0/widget"><code>Widget</code></a>)
      expect(docstrings.snippet_html("a `{a: 1}` hash for {Widget the widget}")).to eq "a <code>{a: 1}</code> hash for the widget"
    end

    it "never lets a {…} reach across the edge of a code span" do
      expect(docstrings.html("Call `call {` then {Widget}, then `}`.")).to eq <<~HTML
        <p>Call <code>call {</code> then <a href="/api/fixture_gem/1.0/widget"><code>Widget</code></a>, then <code>}</code>.</p>
      HTML
    end

    it "still renders a ref with a label that wraps onto the next line" do
      expect(docstrings.html("See {Widget the\nwidget}.")).to include %(<a href="/api/fixture_gem/1.0/widget"><code>the\nwidget</code></a>)
    end
  end

  describe "#inline_html" do
    it "gates links the same way" do
      expect(docstrings.inline_html(text)).to start_with "See the guide, monads, <a href=\"https://ruby-lang.org\">"
    end
  end

  describe "#snippet_html" do
    it "renders no link at all, as a snippet sits inside a link" do
      expect(docstrings.snippet_html(text)).to eq "See the guide, monads, Ruby, below and Widget."
    end
  end

  describe "#text" do
    it "is plain text with entities decoded" do
      expect(docstrings.text("Builds `Hash<K, V>` & {Widget} *now*.")).to eq "Builds Hash<K, V> & Widget now."
    end
  end
end
