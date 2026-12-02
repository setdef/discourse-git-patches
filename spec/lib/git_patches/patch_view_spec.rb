# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_view"
require_relative "../fixture_email"

RSpec.describe GitPatches::PatchView do
  let(:patch) { FixtureEmail.patch(:single) }

  def html(diff: patch.shown_diff, **changes)
    shown = patch.with(changes: "---\n#{diff}").with(**changes)
    byline = ->(name) { "By #{name}" }
    described_class.new(shown, byline: byline, notice: "Too <long>").to_html
  end

  def author(name) = { author: GitPatches::Author.new(name: name, address: "ada@example.com") }

  it "has the author's name, and the diff in a diff block" do
    expect(html(diff: "+a\n")).to eq(
      "<p>By Ada Example</p>\n<pre data-code-wrap=\"diff\"><code class=\"lang-diff\">+a\n</code></pre>",
    )
  end

  it "escapes the author's name and the diff" do
    expect(html(**author("<b>Ada</b> & Co"))).to include(
      "<p>By &lt;b&gt;Ada&lt;/b&gt; &amp; Co</p>",
    )
    expect(html(diff: "+</code></pre><script>\n")).to include(
      "+&lt;/code&gt;&lt;/pre&gt;&lt;script&gt;",
    )
  end

  it "has no line naming an author with no name, and never an address" do
    expect(html(**author(""))).not_to include("By")
    expect(html).not_to include("ada@example.com")
  end

  it "leaves out the carriage returns at the end of a file's lines" do
    expect(html(diff: "+a\r\n")).to include(">+a\n<")
  end

  it "shows a symbol in place of each control character but tabs and line feeds" do
    {
      "\e[31m" => "␛[31m",
      "\x7F" => "␡",
      "\f" => "␌",
      "\0" => "␀",
      "a\rb" => "a␍b",
      "\u0085" => "&lt;U+0085&gt;",
      "\e\0\x7F\u0085\a" => "␛␀␡&lt;U+0085&gt;␇",
    }.each { |text, shown| expect(html(diff: "+\t#{text}\n")).to include(">+\t#{shown}\n<") }
  end

  it "shows a replacement character for bytes that aren't UTF-8" do
    expect(html(diff: "+Zoë caf\xE9\n")).to include(">+Zoë caf\uFFFD\n<")
  end

  describe "a diff too long to show" do
    let(:stat) { " a | 1 +\n 1 file changed\n\n" }

    def diff_of(length) =
      "#{stat}diff --git a/a b/a\n".then { |head| head + "+" * (length - head.size) }

    it "is replaced by its diffstat and a notice" do
      expect(html(diff: diff_of(150_001))).to eq(
        "<p>By Ada Example</p>\n<pre data-code-wrap=\"plaintext\"><code class=\"lang-plaintext\">" \
          " a | 1 +\n 1 file changed\n</code></pre>\n<p>Too &lt;long&gt;</p>",
      )
    end

    it "is one longer than the limit" do
      expect(html(diff: diff_of(150_000))).not_to include("Too")
    end

    it "is replaced by the notice alone when nothing comes before the first file" do
      changes = "diff --git a/a b/a\n#{"+" * 150_000}"
      expect(html(changes: changes)).to eq("<p>By Ada Example</p>\n<p>Too &lt;long&gt;</p>")
    end

    it "is replaced by the notice alone when its diffstat is too long as well" do
      expect(html(diff: "#{" a | 1 +\n" * 20_000}diff --git a/a b/a\n")).to eq(
        "<p>By Ada Example</p>\n<p>Too &lt;long&gt;</p>",
      )
      exact = "#{"+" * 150_000}\ndiff --git a/a b/a\n"
      expect(html(diff: exact)).to include("lang-plaintext")
      expect(html(diff: "+#{exact}")).not_to include("lang-plaintext")
    end
  end
end
