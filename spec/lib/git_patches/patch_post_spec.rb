# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_post"
require_relative "../fixture_email"

RSpec.describe GitPatches::PatchPost do
  def patch_of(fixture) = FixtureEmail.patch(fixture)

  it "shows the commit message in a text block, the author's name, and the whole diff in a diff block" do
    patch = patch_of(:single)
    expect(described_class.new(patch).to_s).to eq(<<~POST)
      ```text
      Greet by name

      A greeting reads warmer with the reader's name in it.

      Signed-off-by: Ada Example <ada@example.com>
      ```

      <p>Author: Ada Example</p>

      ```diff
      #{patch.shown_diff}```
    POST
  end

  describe "a commit message that would mean something as Markdown, BBCode, or Discourse's extensions" do
    {
      "a heading" => "# A heading",
      "a quote" => "> A quote",
      "emphasis" => "*emphasis*, _emphasis_, and **strong**",
      "a link" => "[a link](https://example.com/link)",
      "an image" => "![an image](https://example.com/image.png)",
      "HTML" => "<b>bold</b> &amp; <i>italic</i>",
      "BBCode" => "[quote]A quote in BBCode[/quote]\n[details=Summary]Hidden text[/details]",
      "a mention" => "Cc: @reviewer",
      "a hashtag" => "See #announcements here.",
      "an emoji" => "Thanks :smile: :)",
      "a URL on a line of its own" => "https://example.com/onebox",
      "line breaks and indentation" =>
        "One line\nthe next\n\n    an indented line\n    - a list item",
    }.each do |what, message|
      it "puts #{what} in the text block, character for character" do
        patch = patch_of(:single).with(message: message)
        expect(described_class.new(patch).to_s).to start_with(
          "```text\nGreet by name\n\n#{message}\n```\n\n",
        )
      end
    end

    it "fences a message with a line of backticks so that the line doesn't close its block" do
      patch = patch_of(:single).with(message: "```\nA line of three backticks opens a code block.")
      expect(described_class.new(patch).to_s).to start_with(
        "````text\nGreet by name\n\n```\nA line of three backticks opens a code block.\n````\n\n",
      )
    end
  end

  it "names the author from the in-body From: line, by name only" do
    post = described_class.new(patch_of(:other_author)).to_s
    expect(post).to include("\n\n<p>Author: Zoë Example</p>\n\n")
    expect(post).not_to include("zoe@example.com>\n\n<p>Author")
  end

  it "shows an author's name with markup in it as written" do
    post = described_class.new(patch_of(:markup)).to_s
    expect(post).to include(
      "\n\n<p>Author: Zoë :smile: *Example* [b]bold[/b] #announcements</p>\n\n",
    )
  end

  it "escapes HTML in an author's name" do
    author = GitPatches::Author.new(name: "Ada <b>Example</b> & Co", address: "ada@example.com")
    post = described_class.new(patch_of(:single).with(author: author)).to_s
    expect(post).to include("\n\n<p>Author: Ada &lt;b&gt;Example&lt;/b&gt; &amp; Co</p>\n\n")
  end

  it "fences a diff with backtick runs so that no line of it closes the block" do
    patch = patch_of(:fences)
    post = described_class.new(patch).to_s
    expect(post).to end_with("``````diff\n#{patch.shown_diff}``````\n")
  end

  it "words the line naming the author with the byline it is given" do
    post = described_class.new(patch_of(:single), byline: ->(name) { "Auteur : #{name}" }).to_s
    expect(post).to include("\n\n<p>Auteur : Ada Example</p>\n\n")
  end

  it "leaves out the text block of a patch with no message" do
    patch = patch_of(:single).with(summary: "", message: "")
    expect(described_class.new(patch).to_s).to start_with("<p>Author: Ada Example</p>\n\n")
  end

  it "leaves out the line naming the author when the patch gives no name" do
    patch =
      patch_of(:single).with(author: GitPatches::Author.of("ada@example.com", "ada@example.com"))
    expect(described_class.new(patch).to_s).not_to include("Author:")
  end
end
