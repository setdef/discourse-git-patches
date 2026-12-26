# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for a subject and other headers" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  describe "with a subject that git could read as something else" do
    [
      "[PATCH] =?UTF-8?Q?Do_something_else?=",
      "[PATCH] a\tb   c",
      "[PATCH] a\nFrom: Eve <eve@example.com>",
      "Re: RE: [PATCH v2 2/3] [x] : re: Greet",
      "[PATCH] [unclosed",
      "red: not a reply",
      "re:",
      "RE: ",
      "[PATCH] re: Re:",
      "\u00A0[PATCH] a",
      "[PATCH] trailing spaces  ",
      "[PATCH] one\ntwo\nthree",
      "[PATCH] From eve Mon Sep 17 00:00:00 2001",
      "",
      nil,
    ].each do |subject|
      it("is the same, from #{subject.inspect}") { expect_the_same(email(subject: subject)) }
    end
  end

  it "makes the same commit of an email with a header that git reads twice" do
    again =
      "Subject: [PATCH] Other\nDate: Mon, 2 Nov 2026 10:00:00 +0000\nFrom: Zoë <zoe@example.com>\n"
    expect(expect_the_same(again.b + email).summary).to eq("Greet by name")
    expect(expect_the_same(email.sub("Content-Type") { "#{again}Content-Type".b }).summary).to eq(
      "Other",
    )
  end

  it "isn't offered for two emails in one, and is for one with an mbox line" do
    line = "From ada@example.com Mon Sep 17 00:00:00 2001\n"
    expect(problem_with("#{line}#{email}#{line}#{email}")).to eq(:unreadable)
    expect_the_same(line + email)
  end

  it "makes the same commit of an email with a huge subject" do
    ["a" * 200_000, "#{"=?UTF-8?Q?a?= " * 20_000}x", "#{"[]" * 20_000} x"].each do |subject|
      expect_the_same(email(subject: subject))
    end
    expect_the_same(email(body: "Subject: a\n#{" b\n" * 10_000}\nWhy\n---\n#{diff}"))
  end
end
