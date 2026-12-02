# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_file"
require_relative "../fixture_email"
require_relative "../git_mailinfo"

RSpec.describe GitPatches::PatchFile do
  def patch_of(fixture) = FixtureEmail.patch(fixture)

  it "writes the author, date, subject, message, a --- line, and the diff" do
    patch = patch_of(:other_author)
    expect(described_class.new(patch).to_s).to eq(<<~PATCH.chomp.b)
      From: Zoë Example <zoe@example.com>
      Date: Fri, 6 Nov 2026 10:00:00 +0000
      Subject: [PATCH] Exclaim the greeting

      From: Zoë Example <zoe@example.com>

      Signed-off-by: Zoë Example <zoe@example.com>
      #{patch.changes.force_encoding("UTF-8")}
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

  describe "what git am reads in it" do
    def read(**changes)
      file = described_class.new(patch_of(:single).with(**changes)).to_s
      expect(file.partition("\n\n").first.lines.size).to eq(3)
      GitMailinfo.read(file).first
    end

    [
      "(Eve)",
      "((Eve))",
      "(Eve) (E)",
      'Eve "E" \\ Q',
      "Eve (a comment",
      "=?UTF-8?Q?Eve?=",
      "é,;",
    ].each do |name|
      it "is an author named #{name}" do
        author = GitPatches::Author.new(name: name, address: "eve@example.com")
        commit = read(author: author)
        expect([commit.author, commit.address]).to eq([name, "eve@example.com"])
      end
    end

    {
      "\n[x] Greet" => "[x] Greet",
      " [PATCH] Greet" => "Greet",
      "[PATCH] Greet\r\n\n by  name" => "Greet by name",
      "[PATCH] Greet\t\tthem " => "Greet them",
      "\f[x] Greet" => "\f[x] Greet",
      "[PATCH] =?UTF-8?Q?x?=" => "=?UTF-8?Q?x?=",
    }.each do |subject, summary|
      it "is the subject that it reads in a header of #{subject.inspect}" do
        expect(read(subject: subject).subject).to eq(summary)
      end
    end

    it "is a date with spaces at its ends" do
      expect(read(date: " \tx ").date).to eq(" x ")
    end
  end

  it "leaves out a header the patch has no value for" do
    patch = patch_of(:single).with(date: "", subject: "")
    expect(described_class.new(patch).to_s).to start_with("From: Ada Example <ada@example.com>\n\n")
  end
end
