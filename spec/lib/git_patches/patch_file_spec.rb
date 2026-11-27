# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_file"
require_relative "../fixture_email"

RSpec.describe GitPatches::PatchFile do
  def patch_of(fixture) = GitPatches::Patch.from_email(FixtureEmail.load(fixture))

  it "writes the author, date, subject, message, a --- line, and the diff" do
    patch = patch_of(:other_author)
    expect(described_class.new(patch).to_s).to eq(<<~PATCH.chomp)
      From: Zoë Example <zoe@example.com>
      Date: Fri, 6 Nov 2026 10:00:00 +0000
      Subject: [PATCH] Exclaim the greeting

      Signed-off-by: Zoë Example <zoe@example.com>
      ---
      #{patch.diff}
    PATCH
  end

  it "writes no header of the email but From:, Date:, and Subject:" do
    head = described_class.new(patch_of(:series_member)).to_s.split("\n\n", 2).first
    expect(head.lines.map { |line| line.split(":").first }).to eq(%w[From Date Subject])
  end

  it "goes straight from the headers to the --- line for a commit with only a subject" do
    expect(described_class.new(patch_of(:series_member)).to_s).to include(
      "Subject: [PATCH 2/3] Document the greeting\n\n---\n GUIDE.md",
    )
  end

  it "keeps each header on one line" do
    patch = patch_of(:single).with(subject: "[PATCH] Greet\r\n by name")
    expect(described_class.new(patch).to_s).to include("\nSubject: [PATCH] Greet by name\n")
  end

  it "leaves out a header the patch has no value for" do
    patch = patch_of(:single).with(date: nil)
    expect(described_class.new(patch).to_s).not_to include("Date:")
  end
end
