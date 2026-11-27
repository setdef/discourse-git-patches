# frozen_string_literal: true

require_relative "../../../lib/git_patches/literal_paragraph"

RSpec.describe GitPatches::LiteralParagraph do
  it "writes the text as one line of HTML, a paragraph that Markdown passes through" do
    expect(described_class.new("Author: Ada Example").to_s).to eq("<p>Author: Ada Example</p>\n")
  end

  it "escapes the characters that HTML reads as markup" do
    expect(described_class.new(%(<b>Ada</b> & "Zoë" 'Cy')).to_s).to eq(
      "<p>&lt;b&gt;Ada&lt;/b&gt; &amp; &quot;Zoë&quot; &#39;Cy&#39;</p>\n",
    )
  end

  it "leaves Markdown, BBCode, mentions, hashtags, emoji, and URLs as they are" do
    text = "# *Ada* _Zoë_ [b]Cy[/b] @reviewer #announcements :smile: https://example.com/a"
    expect(described_class.new(text).to_s).to eq("<p>#{text}</p>\n")
  end

  it "keeps each line break as a break in the paragraph, on the one line" do
    expect(described_class.new("Ada\n\nZoë\r\nCy").to_s).to eq("<p>Ada<br><br>Zoë<br>Cy</p>\n")
  end
end
