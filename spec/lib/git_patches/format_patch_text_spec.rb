# frozen_string_literal: true

require_relative "../../../lib/git_patches/format_patch_text"
require_relative "../fixture_email"

RSpec.describe GitPatches::FormatPatchText do
  def text_of(fixture) = described_class.new(FixtureEmail.body(fixture))

  def patch?(text) = described_class.new(text).patch?

  describe "#patch?" do
    it "recognizes a single patch, a series member, and a patch with in-body headers" do
      fixtures = %i[single series_member other_author fences]
      expect(fixtures.map { |fixture| text_of(fixture).patch? }).to all(be(true))
    end

    it "leaves out a cover letter, which has a diffstat but no diff" do
      expect(text_of(:cover_letter).patch?).to be(false)
    end

    it "leaves out a reply that quotes a patch" do
      expect(text_of(:reply).patch?).to be(false)
    end

    it "leaves out an email with no text" do
      expect(patch?("")).to be(false)
    end

    it "leaves out a diff with no --- line and diffstat before it" do
      text = "Try this:\n\ndiff --git a/x b/x\n--- a/x\n+++ b/x\n@@ -1 +1 @@\n-a\n+b\n"
      expect(patch?(text)).to be(false)
    end

    it "leaves out a --- line with no diffstat before the diff" do
      expect(patch?("Notes\n---\nnot a diffstat\n\ndiff --git a/x b/x\n")).to be(false)
    end

    it "accepts notes between the --- line and the diffstat" do
      text = "Fix it\n---\nChanges in v2: none\n\n x | 2 +-\n\ndiff --git a/x b/x\n"
      expect(patch?(text)).to be(true)
    end

    {
      " x | 0" => true,
      " x |  2 ++" => true,
      " x | 2" => true,
      " x | 2 +-" => true,
      " x | 12+-" => true,
      " x | Bin 0 -> 68 bytes" => true,
      "  x | 2 +-" => true,
      "x | 2 +-" => false,
      " x | 2 +- more" => false,
      " x | y" => false,
      " x |2 +-" => false,
      " x | Binary" => false,
    }.each do |stat, patch|
      it "#{patch ? "accepts" : "doesn't accept"} #{stat.inspect} as a diffstat's line" do
        expect(patch?("Fix it\n---\n#{stat}\n\ndiff --git a/x b/x\n")).to be(patch)
      end
    end

    it "leaves out a diff whose header is not at the start of its line" do
      expect(patch?("Fix it\n---\n x | 2 +-\n\n see diff --git a/x b/x\n")).to be(false)
    end

    it "leaves out a diffstat after the diff" do
      expect(patch?("Fix it\n---\ndiff --git a/x b/x\n x | 2 +-\n")).to be(false)
    end

    it "leaves out a line of more than three hyphens" do
      expect(patch?("Fix it\n----\n x | 2 +-\n\ndiff --git a/x b/x\n")).to be(false)
    end

    it "accepts spaces after the --- line, and a carriage return at the end of each line" do
      text = "Fix it\n--- \t\n x | 2 +-\n\ndiff --git a/x b/x\n"
      expect(patch?(text)).to be(true)
      expect(patch?(text.gsub("\n", "\r\n"))).to be(true)
    end

    it "recognizes a patch in bytes that aren't text" do
      expect(patch?("Fix \xFF\n---\n \xFF | 2 +-\n\ndiff --git a/\xFF b/\xFF\n")).to be(true)
    end
  end

  describe "#message" do
    def message(text) = described_class.new("#{text}---\n x | 2 +-\n\ndiff --git a/x b/x\n").message

    it "is the text above the --- line, for a person to read" do
      expect(message("\nWhy\n\nAnd é\n\n")).to eq("Why\n\nAnd é")
      expect(message("")).to eq("")
    end

    it "has a replacement for bytes that aren't UTF-8, and no carriage return at a line's end" do
      expect(message("Wh\xFFy\r\nmore\r\n")).to eq("Wh\u{FFFD}y\nmore")
    end

    it "has no carriage return at the end of any of its lines" do
      expect(message("Why\r\nand\r\nmore\r\n\r\nlast\r\n")).to eq("Why\nand\nmore\n\nlast")
    end

    it "keeps a From: that doesn't start the text" do
      expect(message("Why: From: here\n\nmore\n")).to eq("Why: From: here\n\nmore")
      expect(message("Why\nFrom: here\n\nmore\n")).to eq("Why\nFrom: here\n\nmore")
    end

    it "leaves out the From: line that a patch by someone else starts with, and its address" do
      expect(message("From: Zoë <zoe@example.com>\n\nWhy\n\nFrom: here\n")).to eq(
        "Why\n\nFrom: here",
      )
      expect(message("from: Zoë <zoe@example.com>\nDate: today\n\nWhy\n")).to eq("Why")
      expect(message("From: Zoë <zoe@example.com>\n")).to eq("")
    end
  end
end
