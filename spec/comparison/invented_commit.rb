# frozen_string_literal: true

require_relative "invented_email"

# A commit that nobody made, with what people put in commits, and the way to send it.
class InventedCommit
  # The files before a change, and after it.
  Change = Data.define(:before, :after)

  def self.edit(path, before, after) =
    Change.new(before: { path => before }, after: { path => after })

  def self.file(path, text) = Change.new(before: {}, after: { path => text })

  NAMES = [
    "Ivo Quill",
    "Żaneta",
    "René Île",
    "Quill, Ivo",
    "Ivo Quill Jr.",
    'Ivo "Ink" Quill',
    "Ivo (Ink) Quill",
    "(Ivo)",
    "(Ivo",
    "☕",
    "007",
    "ivo@pots",
    "=?UTF-8?Q?Ivo?=",
    "Ivo #{"long " * 20}Quill",
    "Pots: Ivo;",
    "שלום",
  ].freeze
  SUMMARIES = [
    "Mend the pot",
    "réparer 茶",
    "[lids] Mend the pot",
    "[a[b]c] Mend",
    "Re: Mend",
    "re:",
    "PATCH the lid",
    "Mend  it\ttwice",
    "Support =?UTF-8?Q?x?= in lids",
    "From: lid",
    "--- a/lid",
    "diff --git a/x b/x",
    "ż" * 90,
    "wide " * 380,
    " Mend ",
    "Mend the pot\nand the lid",
    "100% =20 snake_case żółw",
  ].freeze
  LINES = InventedEmail::LINES + ["> a", ".", "..", "--boundary", "```", "# a", "u" * 3000]
  MIXED = "one\r\ntwo\nthree\r\n"
  CHANGES = [
    edit("a.txt", "one\n", "two\n"),
    edit("a.txt", "one\ntwo", "one\ntwo\n"),
    edit("a.txt", "one\n", "one"),
    edit("a.txt", "one\n", ""),
    edit("a.txt", "one\r\ntwo\r\n", "one\r\nthree\r\n"),
    edit("a.txt", "one\r\ntwo\r\n", "one\ntwo\n"),
    edit("a.txt", MIXED, MIXED.sub("two", "deux")),
    edit("a.txt", "a\rb\nc\n", "a\rb\nd\n"),
    edit("a.txt", "﻿hello\nthere\n", "﻿hello\nwhere\n"),
    edit("a.txt", "naïve 茶\n", "naïf ☕\n"),
    edit("a.txt", "cr\xE8me\nplain\n", "cr\xE8me\nfancy\n"),
    edit("a.txt", "cr\xE8me\nplain\n", "cr\xE9me\nplain\n"),
    edit("a.txt", "\x92\x83\nplain\n", "\x92\x83\nfancy\n"),
    edit("a.bin", "\x89PNG\0\1\2", "\0\xFF\xFE"),
    edit("a.c", "int a;\n\f\nint b;\n", "int a;\n\f\nint bb;\n"),
    edit("a.txt", "\e[1mbold\nplain\n", "\e[1mbold\nplane\n"),
    edit("a b/ü.txt", "y\n", "why\n"),
    Change.new(before: { "old.txt" => "gone\n" }, after: {}),
    Change.new(before: { "old.txt" => "kept\n" * 9 }, after: { "box/new.txt" => "kept\n" * 9 }),
    file("new.txt", ""),
    file("new.txt", "\n\n\n"),
    file("new.txt", "a\r\nb\r\r\n\r"),
    file("new.txt", "a  \n  \n\t\n \n-- \n"),
    file("new.txt", "=\n==\n=41=3D\na=\n=20\n"),
    file("new.txt", "--\n---\n----\n- -- \n"),
    file("new.txt", "From ivo@example.com Mon Jan  1 10:00:00 2024\n>From there\nFrom: a\n\nx\n"),
    file("new.txt", "diff --git a/q b/q\n--- a/q\n+++ b/q\n@@ -1 +1 @@\n-x\n+y\n"),
    file("new.txt", "=?UTF-8?Q?hi?=\n.\n..\nQUJD\n a | 3 +++\n-- >8 --\n"),
    file("new.txt", "a\u0085b c‮d​\n"),
    file("new.txt", "x\xED\xA0\x80y\xC0\xAF\n"),
    file("new.txt", "a\0b\n"),
    file("new.txt", "wide\n".encode(Encoding::UTF_16LE)),
    file("new.txt", "#{"z" * 900}\n"),
    file("new.txt", "#{"ż" * 4_000}\n"),
    file("new.txt", Array.new(9_000) { |number| "row #{number}\r\n" }.join),
    Change.new(before: {}, after: Array.new(40) { |number| ["many/#{number}", "x\n"] }.to_h),
    file("a\"b\\c.txt", "x\n"),
    file("a => b.txt", "x\n"),
    file("p | 2 +", "x\n"),
    file("b/x b/x", "x\n"),
    file("-n", "x\n"),
    file("#{"deep/" * 30}leaf.txt", "x\n"),
  ].freeze
  ENCODINGS =
    %w[auto 7bit 8bit quoted-printable base64].map { |name| "--transfer-encoding=#{name}" }
  CHARSETS = %w[ISO-8859-1 windows-1252 Shift_JIS KOI8-R].map { |name| "--8bit-encoding=#{name}" }
  OPTIONS = [
    *%w[--attach --inline --no-signature --signature= --signature=à --no-stat --compact-summary],
    *%w[--stat=20,8 --full-index -W -U1 --no-prefix --rfc -v2 -k -n --zero-commit --histogram],
    *%w[--subject-prefix= --src-prefix=old/ --no-encode-email-headers --ignore-all-space],
    *%w[--add-header=X-Pot:hot --in-reply-to=<root@example.com> --no-xmailer --function-context],
    "--from=Nell Teak <nell@example.com>",
  ].freeze
  OUTPUT = %w[UTF-8 UTF-8 UTF-8 ISO-8859-1 Shift_JIS KOI8-R].freeze

  # author, message: as the commit has them.
  # change: a Change.
  # charset: the one that Git writes the message in.
  # options: git send-email's.
  attr_reader :author, :message, :change, :charset, :options

  def initialize(random)
    pick = ->(list) { list.sample(random: random) }
    lines = Array.new(random.rand(0..3)) { pick.call(LINES).b }
    @author = "#{pick.call(NAMES)} <ivo@example.com>"
    @message = [pick.call(SUMMARIES).b, "", *lines, ""].join("\n".b).delete("\0")
    @change = pick.call(CHANGES)
    @charset = pick.call(OUTPUT)
    @options = [pick.call(ENCODINGS), *pick.call([nil, nil, *CHARSETS])]
    @options += [*OPTIONS, "--from=#{@author}"].sample(random.rand(0..2), random: random)
  end
end
