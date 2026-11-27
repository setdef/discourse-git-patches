# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../fixture_email"

RSpec.describe GitPatches::Patch do
  def patch_of(fixture) = described_class.from_email(FixtureEmail.load(fixture))

  describe ".from_email" do
    it "takes the author, date, and subject from the email's headers" do
      patch = patch_of(:single)
      expect(patch.author.to_s).to eq("Ada Example <ada@example.com>")
      expect(patch.date).to eq("Tue, 3 Nov 2026 10:00:00 +0000")
      expect(patch.subject).to eq("[PATCH] Greet by name")
    end

    it "takes the author from an in-body From: line over the sender" do
      expect(patch_of(:other_author).author.to_s).to eq("Zoë Example <zoe@example.com>")
    end

    it "takes an in-body Subject: and Date: over the email's headers" do
      email =
        GitPatches::EmailText.new(
          from: "Ada Example <ada@example.com>",
          date: "Mon, 9 Nov 2026 08:00:00 +0000",
          subject: "Re: [PATCH] Greet by name",
          body:
            "Subject: Greet warmly\nDate: Tue, 3 Nov 2026\n\nWhy\n---\n x | 1 +\n\ndiff --git a/x b/x\n",
        )
      patch = described_class.from_email(email)
      expect([patch.subject, patch.date, patch.message]).to eq(
        ["Greet warmly", "Tue, 3 Nov 2026", "Why"],
      )
    end

    it "is nil for a cover letter and for a reply" do
      expect([patch_of(:cover_letter), patch_of(:reply)]).to eq([nil, nil])
    end
  end

  describe "#summary" do
    def summary_of(subject)
      described_class.new(author: nil, date: nil, subject: subject, message: "", diff: "").summary
    end

    it "drops the bracketed prefixes and Re: as git am does" do
      expect(summary_of("Re: [PATCH v2 2/3] [greeting] Greet by name")).to eq("Greet by name")
    end

    it "keeps brackets after the start of the subject" do
      expect(summary_of("[PATCH] Read [x] as a checkbox")).to eq("Read [x] as a checkbox")
    end

    it "is empty when there is no subject" do
      expect(summary_of(nil)).to eq("")
    end
  end

  describe "#commit_message" do
    it "is the summary, a blank line, and the message" do
      expect(patch_of(:single).commit_message).to eq(<<~MESSAGE.chomp)
        Greet by name

        A greeting reads warmer with the reader's name in it.

        Signed-off-by: Ada Example <ada@example.com>
      MESSAGE
    end

    it "is the summary alone for a commit with only a subject" do
      expect(patch_of(:series_member).commit_message).to eq("Document the greeting")
    end
  end
end
