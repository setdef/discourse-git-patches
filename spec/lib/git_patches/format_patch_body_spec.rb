# frozen_string_literal: true

require_relative "../../../lib/git_patches/format_patch_body"
require_relative "../fixture_email"

RSpec.describe GitPatches::FormatPatchBody do
  def body_of(fixture) = described_class.new(FixtureEmail.load(fixture).body)

  describe "#patch?" do
    it "recognizes a single patch, a series member, and a patch with in-body headers" do
      expect(%i[single series_member other_author fences].map { |f| body_of(f).patch? }).to all(
        be(true),
      )
    end

    it "leaves out a cover letter, which has a diffstat but no diff" do
      expect(body_of(:cover_letter).patch?).to be(false)
    end

    it "leaves out a reply that quotes a patch" do
      expect(body_of(:reply).patch?).to be(false)
    end

    it "leaves out a diff with no --- line and diffstat before it" do
      text = "Try this:\n\ndiff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n"
      expect(described_class.new(text).patch?).to be(false)
    end

    it "leaves out a --- line with no diffstat before the diff" do
      text = "Notes\n---\nnot a diffstat\n\ndiff --git a/x b/x\n"
      expect(described_class.new(text).patch?).to be(false)
    end

    it "accepts notes between the --- line and the diffstat" do
      text = "Fix it\n---\nChanges in v2: none\n\n x | 2 +-\n\ndiff --git a/x b/x\n"
      expect(described_class.new(text).patch?).to be(true)
    end

    it "accepts a binary diffstat line" do
      text = "Add a logo\n---\n logo.png | Bin 0 -> 68 bytes\n\ndiff --git a/logo.png b/logo.png\n"
      expect(described_class.new(text).patch?).to be(true)
    end
  end

  describe "#message" do
    it "is the text before the --- line" do
      expect(body_of(:single).message).to eq(<<~MESSAGE.chomp)
        A greeting reads warmer with the reader's name in it.

        Signed-off-by: Ada Example <ada@example.com>
      MESSAGE
    end

    it "is empty for a commit with only a subject" do
      expect(body_of(:series_member).message).to eq("")
    end

    it "leaves out the in-body headers" do
      expect(body_of(:other_author).message).to eq("Signed-off-by: Zoë Example <zoe@example.com>")
    end
  end

  describe "#headers" do
    it "reads in-body headers, unfolding continued lines" do
      text = "From: Zoë\n Example <zoe@example.com>\nDate: Fri, 6 Nov 2026\n\nFix\n---\n"
      expect(described_class.new(text).headers).to eq(
        "From" => "Zoë Example <zoe@example.com>",
        "Date" => "Fri, 6 Nov 2026",
      )
    end

    it "is empty when the body starts with the message" do
      expect(body_of(:single).headers).to eq({})
    end
  end

  describe "#diff" do
    it "is everything after the --- line, signature included" do
      expect(body_of(:single).diff).to eq(<<~'DIFF' + "-- \n2.54.0\n\n")
         greeting.rb | 4 ++--
         1 file changed, 2 insertions(+), 2 deletions(-)

        diff --git a/greeting.rb b/greeting.rb
        index 4019277..3a2b886 100644
        --- a/greeting.rb
        +++ b/greeting.rb
        @@ -1,3 +1,3 @@
        -def greeting
        -  "Hello"
        +def greeting(name)
        +  "Hello, #{name}"
         end
      DIFF
    end

    it "reads CRLF line endings as LF" do
      text = "Fix\r\n---\r\n x | 2 +-\r\n\r\ndiff --git a/x b/x\r\n"
      expect(described_class.new(text).diff).to eq(" x | 2 +-\n\ndiff --git a/x b/x\n")
    end
  end
end
