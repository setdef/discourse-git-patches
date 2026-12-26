# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for a change" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  describe "with a change where the message would be" do
    [
      "--- /dev/null\n+++ b/evil\n@@ -0,0 +1 @@\n+evil\n",
      "--- \f/dev/null\n+++ b/evil\n@@ -0,0 +1 @@\n+evil\n",
      "--- \v/dev/null\n+++ b/evil\n@@ -0,0 +1 @@\n+evil\n",
      "--- a/evil\n",
      "Index: evil\n",
      "diff -u a b\n",
      "diff - what follows\n",
      "diff --git a/b b/c\nrename from b\nrename to c\n",
    ].each do |change|
      it "shows all that git applies, and nothing of it as the message, from #{change.lines.first.inspect}" do
        [%W[Why\n Why\n], ["", ""]].each do |message, read|
          patch = expect_the_same(email(body: "#{message}#{change}\nMore\n---\n#{diff}"))
          expect(patch.shown_diff).to eq("#{change}\nMore\n---\n#{diff}")
          expect(patch.message).to eq(read)
        end
      end
    end
  end

  ["\a", "\b", "\v", "\e[31m", "\x1A", "\x7F", "\u0085", "\u009B2K", "a\rb", "\r"].each do |control|
    it "makes the same commit of a file with #{control.inspect} in it" do
      patch = expect_the_same(email(body: "Why\n---\n#{diff.sub("+a\n") { "+#{control}b\n" }}"))
      expect(patch.shown_diff).to include("+#{control}b\n")
    end
  end

  it "makes the same commit of an email that doesn't end with a line break" do
    expect(expect_the_same(email.chomp).shown_diff).to end_with("+a\n-- \n2.54.0\n")
    expect(expect_the_same(email(body: "Why\n---\n#{diff}").rstrip).shown_diff).to end_with(
      "2.54.0",
    )
  end

  it "makes the same commit of an email with a NUL in its diff, however it is encoded" do
    body = "Why\n---\n#{diff.sub("+a\n", "+\0\n")}"
    expect_the_same(email(body: body))
    [%w[m base64], %w[M quoted-printable]].each do |as, encoding|
      patch = expect_the_same(email(body: [body].pack(as), encoding: encoding))
      expect(patch.changes).to include("+\0\n")
    end
  end

  it "isn't offered for an email with a NUL outside its diff" do
    expect(problem_with(email(body: "Why\0\n---\n#{diff}"))).to eq(:characters)
    encoded = "=?UTF-8?Q?=00?="
    expect(problem_with(email(subject: encoded))).to eq(:unreadable)
    expect(problem_with(email(from: "E#{encoded} <eve@example.com>"))).to eq(:unreadable)
    expect(
      problem_with(email(body: "From: Eve <e#{encoded}@example.com>\n\nWhy\n---\n#{diff}")),
    ).to eq(:unreadable)
  end
end
