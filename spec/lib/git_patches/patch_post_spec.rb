# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_post"
require_relative "../fixture_email"

RSpec.describe GitPatches::PatchPost do
  def patch_of(fixture) = GitPatches::Patch.from_email(FixtureEmail.load(fixture))

  it "shows the commit message, the author's name, and the whole diff in a diff block" do
    patch = patch_of(:single)
    expect(described_class.new(patch).to_s).to eq(<<~POST)
      Greet by name

      A greeting reads warmer with the reader's name in it.

      Signed-off-by: Ada Example <ada@example.com>

      Author: Ada Example

      ```diff
      #{patch.diff}```
    POST
  end

  it "names the author from the in-body From: line, by name only" do
    post = described_class.new(patch_of(:other_author)).to_s
    expect(post).to include("\n\nAuthor: Zoë Example\n\n")
    expect(post).not_to include("Author: Zoë Example <")
  end

  it "fences a diff with backtick runs so that no line of it closes the block" do
    patch = patch_of(:fences)
    post = described_class.new(patch).to_s
    expect(post).to end_with("``````diff\n#{patch.diff}``````\n")
  end

  it "words the line naming the author with the byline it is given" do
    post = described_class.new(patch_of(:single), byline: ->(name) { "Auteur : #{name}" }).to_s
    expect(post).to include("\n\nAuteur : Ada Example\n\n")
  end

  it "leaves out the line naming the author when the patch gives no name" do
    patch = patch_of(:single).with(author: GitPatches::Author.parse("ada@example.com"))
    expect(described_class.new(patch).to_s).not_to include("Author:")
  end
end
