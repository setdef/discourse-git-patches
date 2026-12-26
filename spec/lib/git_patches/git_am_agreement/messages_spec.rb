# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for a message" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  describe "with a message that git could read as something else" do
    {
      "a second From: line after the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\n\nFrom: Eve Example <eve@example.com>\n\nWhy\n",
      "a second From: line among the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\nFrom: Eve Example <eve@example.com>\n\nWhy\n",
      "a Subject: line after the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\n\nSubject: Do something else\n\nWhy\n",
      "a Date: line after the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\n\nDate: Thu, 1 Jan 1970 00:00:00 +0000\n\nWhy\n",
      "a [PATCH] line after the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\n\n[PATCH] Do something else\n\nWhy\n",
      "an mbox line in the message" =>
        "Why\n\nFrom #{"0" * 40} Mon Sep 17 00:00:00 2001\nFrom: Eve <eve@example.com>\n\nMore\n",
      "a quoted mbox line first" =>
        "From: Zoë Example <zoe@example.com>\n\n>From #{"0" * 40} Mon Sep 17 00:00:00 2001\nWhy\n",
      "a first line of [PATCH] alone" =>
        "[PATCH]\nFrom: Eve Example <eve@example.com>\nDate: Thu, 1 Jan 2015 00:00:00 +0000\nWhy\n",
      "a [PATCH] line alone after the in-body headers" =>
        "From: Zoë Example <zoe@example.com>\n\n[PATCH]\nFrom: Eve Example <eve@example.com>\nWhy\n",
      "an indented first line" => "    an example\nand a line\n",
      "a first line of spaces" =>
        "From: Zoë Example <zoe@example.com>\n\n   \nFrom: Eve <e@example.com>\n",
      "an equals sign and an mbox line" => "a=3Db\nFrom eve@example.com Mon Sep 17 00:00:00 2001\n",
    }.each do |what, message|
      it "makes the same commit of #{what}" do
        expect_the_same(email(body: "#{message}---\n#{diff}"))
      end
    end
  end

  it "makes one commit of a diff with an email after it, and the post shows all it applies" do
    second =
      "From #{"0" * 40} Mon Sep 17 00:00:00 2001\nFrom: Eve <eve@example.com>\n" \
        "Subject: [PATCH] Smuggle\n\n---\n#{diff.gsub("a.txt", "b.txt")}"
    patch = expect_the_same(email(body: "Why\n---\n#{diff}\n#{second}"))
    expect(patch.shown_diff).to include("diff --git a/b.txt b/b.txt")
  end

  describe "with a body that git am reads in one way" do
    {
      "in-body headers" =>
        "From: Zoë Example <zoe@example.com>\nSubject: Other\nDate: Mon, 2 Nov 2026 09:00:00 +0000\n\nWhy\n",
      "a blank line before the in-body headers" =>
        "\n\nFrom: Zoë Example <zoe@example.com>\n\nWhy\n",
      "a folded in-body header" => "Subject: One\n two\n\tthree\n\nWhy\n",
      "an in-body header given twice" =>
        "From: Zoë Example <zoe@example.com>\nFrom: Eve Example <eve@example.com>\n\nWhy\n",
      "a header after the headers" =>
        "From: Zoë Example <zoe@example.com>\n\nSubject: Other\n\nWhy\n",
      "a header after a line that isn't one" => "Why\nFrom: Eve Example <eve@example.com>\n",
      "an encoded name in an in-body header" =>
        "From: =?UTF-8?Q?Zo=C3=AB?= <zoe@example.com>\n\nWhy\n",
      "an encoded name folded in an in-body header" =>
        "From: =?UTF-8?Q?Zo=C3=AB?=\n =?UTF-8?Q?_Example?= <zoe@example.com>\n\nWhy\n",
      "a [PATCH] line first" => "[PATCH] Other\n\nWhy\n",
      "a [PATCH] line, a blank line, and a header" =>
        "[PATCH] Other\n\nFrom: Zoë <zoe@example.com>\n\nWhy\n",
      "a [PATCH] line and an indented line" =>
        "From: Zoë <zoe@example.com>\n[PATCH] Other\n indented\n\nWhy\n",
      "a quoted mbox line first" =>
        ">From #{"0" * 40} Mon Sep 17 00:00:00 2001\nFrom: Zoë <zoe@example.com>\n\nWhy\n",
      "a quoted mbox line and an indented line" =>
        ">From #{"0" * 40} Mon Sep 17 00:00:00 2001\n indented\nWhy\n",
      "an indented line first" => " indented\nFrom: Eve <eve@example.com>\n",
      "a line of spaces first" => "   \nFrom: Eve <eve@example.com>\n",
      "the same header in other cases" => "FROM: Zoë <zoe@example.com>\nsubject: Other\n\nWhy\n",
      "a header with its value on the next line" => "From:\n zoe@example.com\n\nWhy\n",
      "a first line with a header's name inside it" => "Not From: Eve <eve@example.com>\n\nWhy\n",
      "a first line with [PATCH] inside it" => "x [PATCH] y\n\nWhy\n",
      "a first line that starts with [PATCH] and goes on" => "[PATCH]x\n\nWhy\n",
      "a first line with a quoted mbox line inside it" =>
        "x>From #{"0" * 40} Mon Sep 17 00:00:00 2001\nFrom: Eve <eve@example.com>\n\nWhy\n",
      "a first line that goes on after a quoted mbox line" =>
        ">From #{"0" * 40} Mon Sep 17 00:00:00 2001x\nFrom: Eve <eve@example.com>\n\nWhy\n",
      "lines with a file's name, a diff, and an index inside them" =>
        "x --- y\nsee diff -u\nan Index: z\n",
      "only a subject" => "",
      "an empty subject in the body" => "Subject:\n\nWhy\n",
    }.each do |what, message|
      it "makes the same commit, with #{what}" do
        expect_the_same(email(body: "#{message}---\n#{diff}"))
      end
    end
  end
end
