# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for an author" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  describe "with an author that git could read as someone else" do
    [
      "=?UTF-8?Q?Trusted?= <eve@example.com>",
      "=?UTF-8?Q?=3D=3FUTF-8=3FQ=3FTrusted=3F=3D?= <eve@example.com>",
      '"Trusted <trusted@example.com>" <eve@example.com>',
      "trusted@example.com <eve@example.com>",
      "#{"A" * 61} <eve@example.com>",
      "#{"Zë" * 25} <eve@example.com>",
      "(Eve) <eve@example.com>",
      '"Eve \"E.\" Example, Jr." <eve@example.com>',
      'Eve "E." Example <eve@example.com>',
      "Eve (a comment) Example <eve@example.com>",
      'Eve \ Example <eve@example.com>',
      "Eve   Example\t<eve@example.com>",
      "eve@example.com (Eve Example)",
      "eve@example.com",
      "Eve: Example; <eve@example.com>",
      '"((Eve))" <eve@example.com>',
      "'Eve., <eve@example.com>",
      "'.,;' <eve@example.com>",
      "\u200B <eve@example.com>",
      "<eve@example.com>",
      "'(Eve)' <eve@example.com>",
      "#{"A" * 60} <eve@example.com>",
      '"..Eve,, " <eve@example.com>',
      '"Eve" "E." "Example" <eve@example.com>',
      '"E\\v\\e" <eve@example.com>',
      "(Eve Example <eve@example.com>",
      "Eve Example) <eve@example.com>",
      "Eve \t Van \t Example <eve@example.com>",
      "eve@example.com   (Eve Example)",
      '"Eve"<eve@example.com>',
      "Ivo Quill Jr. <ivo@example.com>",
      "Ivo <ivo@example.com> (he/him)",
      'Ivo "Ink" Quill <ivo@example.com>',
      "Ivo; Quill <ivo@example.com>",
      "☕ <ivo@example.com>",
      "- <ivo@example.com>",
      '"Eve"   <eve@example.com>',
      "Eve <a b@example.com>",
      "Eve <a@example.com b>",
      "Eve < a@example.com >",
      "Eve eve@example.com (Eve)",
      "eve@example.com (Eve) x",
      "eve@example.com (Eve \\) Example)",
      '"eve@pots" <eve@example.com>',
      '"(Eve)" <eve@example.com>',
      "<a@example.com> <b@example.com>",
      "Eve <eve>",
      "<eve>",
      "eve <eve>",
      "Eve Jr., (E) <eve q>",
      '"Eve" <eve>',
      "(Eve) <e(v)e>",
      "Eve <e\"ve>",
      "a@b@c.example <x>",
      "eve@example.com(Eve Example)",
      "Eve <eve@example.com(Eve>",
      "Eve <eve@>",
      "Eve <@>",
      "Eve <eve@example.com,>",
      "Eve <a@b<c>",
      'Eve <"e v"@example.com>',
      'Eve <e\\ve@example.com>',
      'Eve <"e\"v"@example.com>',
      'Eve <"e\\\\v"@example.com>',
      "Eve <=?UTF-8?Q?e=28?=@example.com>",
      "Eve <=?UTF-8?Q?e=22v?=@example.com>",
      "Eve <=?UTF-8?Q?eve=3D=3F?=>",
      "Eve <eve@\u00E9.example>",
    ].each do |from|
      it("credits the same author, from a header of #{from[0, 60]}") do
        expect_the_same(email(from: from))
      end

      it("credits the same author, from an in-body line of #{from[0, 60]}") do
        expect_the_same(email(body: "From: #{from}\n\nWhy\n---\n#{diff}"))
      end
    end

    ["Eve", "", "Eve <>", "Eve < >", "eve>", "<eve"].each do |from|
      it "isn't offered for a From: of #{from.inspect}, in which git reads no address" do
        expect(problem_with(email(from: from))).to eq(:author)
      end
    end
  end

  it "credits an author whose name has a character that reverses the text after it" do
    expect_the_same(email(from: "\u202EelpmaxE adA <eve@example.com>"))
  end
end
