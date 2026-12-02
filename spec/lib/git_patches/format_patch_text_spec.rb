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
end
