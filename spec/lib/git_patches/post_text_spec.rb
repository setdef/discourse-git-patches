# frozen_string_literal: true

require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/post_text"
require_relative "../fixture_email"

RSpec.describe GitPatches::PostText do
  let(:patch) { FixtureEmail.patch(:single) }

  def text(changes = {}, lengths: 20..32_000)
    described_class.new(patch.with(**changes), lengths: lengths, filler: "By email.").to_s
  end

  it "is the commit message in a text block" do
    expect(text).to eq(<<~TEXT.chomp)
      ```text
      Greet by name

      A greeting reads warmer with the reader's name in it.

      Signed-off-by: Ada Example <ada@example.com>
      ```
    TEXT
  end

  it "fences a message with a line of backticks so that the line doesn't close its block" do
    expect(text({ message: "```\n@all" })).to eq("````text\nGreet by name\n\n```\n@all\n````")
  end

  it "has a replacement for each control character but tabs and line feeds" do
    expect(text({ message: "a\0b\e\tc\u0085" })).to include("a\uFFFDb\uFFFD\tc\uFFFD")
  end

  it "has a sentence under a message too short for a post" do
    short = { summary: "a", message: "" }
    expect(text(short)).to eq("```text\na\n```\nBy email.")
    expect(text(short, lengths: 13..100)).to eq("```text\na\n```")
    expect(text(short, lengths: 14..100)).to end_with("By email.")
    expect(text(short, lengths: 14..23)).to eq("```text\na\n```\nBy email.")
    expect(text(short, lengths: 14..22)).to eq("By email.")
  end

  it "is the sentence alone for a patch with no message, or with one too long for a post" do
    expect(text({ summary: "", message: "" })).to eq("By email.")
    expect(text({ summary: "", message: "" }, lengths: 0..100)).to eq("By email.")
    expect(text(lengths: 20..text.length)).to eq(text)
    expect(text(lengths: 20..text.length - 1)).to eq("By email.")
  end
end
