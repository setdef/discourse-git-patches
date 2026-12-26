# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for a random body" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  describe "with a body made at random of lines that mean something to git" do
    let(:lines) do
      [
        "",
        "",
        "   ",
        "Why",
        "    indented",
        "From: Eve Example <eve@example.com>",
        "from: Zoë <zoe@example.com>",
        "Subject: Other",
        " continued",
        "Date: Mon, 2 Nov 2026 09:00:00 +0000",
        "[PATCH] Other",
        ">From #{"0" * 40} Mon Sep 17 00:00:00 2001",
        "From eve@example.com Mon Sep 17 00:00:00 2001",
        "From here",
        "---",
        "--- ",
        "--- x",
        "---\t",
        "----",
        "diff -u a b",
        "diff --git a/x b/x",
        "Index: x",
        " a.txt | 1 +",
        "-- >8 --",
        "-- ",
        "a=3D",
        "=?UTF-8?Q?x?=",
        "Content-Type: text/plain; charset=x-none",
        "```",
        "@reviewer",
        "a\rb",
        "é",
      ]
    end

    40.times do |seed|
      it "makes the same commit, or isn't offered, with seed #{seed}" do
        random = Random.new(seed)
        message = Array.new(random.rand(0..6)) { lines.sample(random: random) }
        tail = Array.new(random.rand(0..4)) { lines.sample(random: random) }
        raw = email(body: [*message, "---\n#{diff}", *tail, ""].join("\n"))
        read = emailed(raw)
        read.problem || expect_the_same(raw, read)
      end
    end
  end
end
