# frozen_string_literal: true

require_relative "../../../lib/git_patches/git_reading"
require_relative "../../../lib/git_patches/patch"
require_relative "../fixture_email"

RSpec.describe GitPatches::Patch do
  def patch_of(fixture) = FixtureEmail.patch(fixture)

  describe ".of" do
    def of(name: "Ada", date: "today", changes: "---\n", subject: "[PATCH] Greet")
      info = "Author: #{name}\nEmail: ada@example.com\nSubject: Greet\nDate: #{date}\n"
      reading = GitPatches::GitReading.of(info: info, message: "Why\n", changes: changes)
      described_class.of(reading, subject: subject)
    end

    it "has what Git reads, and the subject as it was sent" do
      expect(of).to have_attributes(
        author: GitPatches::Author.new(name: "Ada", address: "ada@example.com"),
        date: "today",
        subject: "[PATCH] Greet",
        summary: "Greet",
        message: "Why\n",
        changes: "---\n",
      )
    end

    it "has an author with no name where Git reads the address as the name" do
      expect(of(name: "ada@example.com").author).not_to be_named
    end

    it "has a replacement for each byte that isn't UTF-8, outside the changes" do
      patch = of(name: "\xFF", date: "\xFF", changes: "\xFF", subject: "\xFF")
      expect([patch.author.name, patch.date, patch.subject].uniq).to eq(["\uFFFD"])
      expect(patch.changes).to eq("\xFF".b)
    end

    it "has its changes in bytes, whatever encoding it is given them in" do
      expect(of.with(changes: "é").changes).to eq("é".b)
    end
  end

  describe "#shown_diff" do
    it "is everything after the --- line, signature included" do
      expect(patch_of(:single).shown_diff).to eq(<<~'DIFF' + "-- \n2.54.0\n\n")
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

    it "has no line of only dashes and spaces at its start, and any other that Git starts at" do
      ["---\n", "--- \t\r\n"].each do |line|
        expect(patch_of(:single).with(changes: "#{line}+a\n").shown_diff).to eq("+a\n")
      end
      ["--- a/a\n", "diff --git a/a b/a\n", "diff -u\n", "Index: a\n", "---\f\n"].each do |line|
        expect(patch_of(:single).with(changes: "#{line}+a\n").shown_diff).to eq("#{line}+a\n")
      end
    end

    it "is text, with a replacement for bytes that aren't UTF-8, and NULs where they are" do
      patch = patch_of(:single).with(changes: "---\n+é\xE9\0\n")
      expect(patch.shown_diff).to eq("+é\uFFFD\0\n")
    end
  end

  describe ".unread" do
    it "has the message, and nothing else" do
      expect(described_class.unread("Why")).to eq(
        described_class.new(
          author: GitPatches::Author.new(name: "", address: ""),
          date: "",
          subject: "",
          summary: "",
          message: "Why",
          changes: "",
        ),
      )
    end
  end

  describe "#diffstat" do
    it "is what comes before the first line that starts a file's changes" do
      stat = "See diff --git below.\n x | 1 +"
      files = "diff --git a/x b/x\ndiff --git a/y b/y\n"
      patch = patch_of(:single).with(changes: "---\n#{stat}\n\n#{files}")
      expect(patch.diffstat).to eq(stat)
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

    it "has no blank line at either end of the message, and keeps its indentation" do
      patch = patch_of(:single).with(summary: "Greet", message: "\n \n  Why\n\nMore\n\n")
      expect(patch.commit_message).to eq("Greet\n\n  Why\n\nMore")
    end

    it "is the message alone of a patch of which no more is known" do
      expect(described_class.unread("Why").commit_message).to eq("Why")
    end
  end
end
