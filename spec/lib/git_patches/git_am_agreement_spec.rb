# frozen_string_literal: true

require "mail"
require_relative "../../../lib/git_patches/mail_reader"
require_relative "../../../lib/git_patches/patch_file"
require_relative "../git_mailinfo"
require_relative "../quick_git"

# git am has to make the same commit of a patch file as of the email that the patch
# came in, or the patch isn't offered.
RSpec.describe "git am on a patch file" do # rubocop:disable RSpec/DescribeClass
  let(:diff) { <<~DIFF }
     a.txt | 1 +
     1 file changed, 1 insertion(+)

    diff --git a/a.txt b/a.txt
    new file mode 100644
    index 0000000..7898192
    --- /dev/null
    +++ b/a.txt
    @@ -0,0 +1 @@
    +a
    -- 
    2.54.0

  DIFF

  def email(
    body: "Why\n---\n#{diff}",
    from: "Ada Example <ada@example.com>",
    subject: "[PATCH] Greet by name",
    type: "text/plain; charset=UTF-8",
    encoding: nil
  )
    headers = {
      "From" => from,
      "Date" => "Tue, 3 Nov 2026 10:00:00 +0000",
      "Subject" => subject,
      "Content-Type" => type,
      "Content-Transfer-Encoding" => encoding,
    }
    head = headers.compact.map { |name, value| "#{name}: #{value}\n".b }.join
    "#{head}\n".b + body.b
  end

  def polled(raw) = GitPatches::Arrival.new(bytes: raw.b, source: :pop3_poll)

  # As Discourse has the email and the plugin gets it, over POP3.
  def emailed(raw) = GitPatches::MailReader.read(raw.dup.force_encoding("UTF-8").scrub, polled(raw))

  # read: what the plugin read in the email, when it has read it already.
  # Returns the patch, which has to be offered.
  def expect_the_same(raw, read = emailed(raw))
    expect(read&.problem).to be_nil
    file = GitPatches::PatchFile.new(read.patch).to_s
    commits = GitMailinfo.read(raw)
    expect(commits.size).to eq(1)
    expect(GitMailinfo.read(file)).to eq(commits), -> { "of the file:\n#{file}" }
    read.patch
  end

  def problem_with(raw) = emailed(raw).problem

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

  ["\u0080", "\u0085", "\u009B2K", "\u009F"].each do |control|
    it "isn't offered for an email with #{control.inspect}, where a terminal would print it" do
      expect(problem_with(email(subject: "[PATCH] Greet#{control}"))).to eq(:characters)
      expect(problem_with(email(body: "Why#{control}\n---\n#{diff}"))).to eq(:characters)
    end
  end

  it "credits an author whose name has a character that reverses the text after it" do
    expect_the_same(email(from: "\u202EelpmaxE adA <eve@example.com>"))
  end

  it "isn't offered for an email with a control character, and is with a form feed in its diff" do
    [
      "Why\e[8m\n",
      "\fWhy\n",
      "\f\n",
      "Subject: \flids\n\n",
      "W\rhy\n",
      "Subject: a\fb\n\n",
    ].each do |message|
      expect(problem_with(email(body: "#{message}---\n#{diff}"))).to eq(:characters)
    end
    expect_the_same(email(body: "Why\n---\n#{diff.sub("+a\n", "+\f\n")}"))
  end

  ["\a", "\b", "\v", "\e[31m", "\x1A", "\x7F", "\u0085", "\u009B2K", "a\rb", "\r"].each do |control|
    it "makes the same commit of a file with #{control.inspect} in it" do
      patch = expect_the_same(email(body: "Why\n---\n#{diff.sub("+a\n") { "+#{control}b\n" }}"))
      expect(patch.shown_diff).to include("+#{control}b\n")
    end
  end

  describe "with carriage returns at the end of its lines" do
    def quoted(text) = text.b.gsub(/[=\r\x80-\xFF]/n) { |byte| format("=%02X", byte.ord) }

    def base64(text) = [text.b].pack("m")

    { "quoted-printable" => :quoted, "base64" => :base64 }.each do |encoding, encode|
      it "makes the same commit of a #{encoding} email, with the line endings of the file it changes" do
        crlf = diff.sub("+a\n", "+a=3D\r\n")
        raw = email(body: send(encode, "Why = not é\n---\n#{crlf}"), encoding: encoding)
        expect(expect_the_same(raw).shown_diff).to eq(crlf.delete("\r"))
      end

      ["+a\rb\r\n", "+a\r\r\n", "diff --git a/x b/x\r\n", "+é=\r\n", "+a=3D", "+a\r"].each do |line|
        it "makes the same commit of a #{encoding} email with #{line.inspect} at the end of its diff" do
          body = "Why\n---\n#{diff}#{line}"
          patch = expect_the_same(email(body: send(encode, body), encoding: encoding))
          expect(patch.changes).to end_with(line.b)
        end
      end

      it "makes the same commit of a #{encoding} email with them at the end of every line" do
        body = send(encode, "Subject: Other\n\nWhy\n---\n#{diff}".gsub("\n", "\r\n"))
        raw = email(body: body, encoding: encoding)
        read = emailed(raw)
        read.problem || expect_the_same(raw, read)
      end
    end

    it "makes the same commit of an email that a mail server put them in" do
      expect_the_same(email.gsub("\n", "\r\n"))
      wrapped =
        email(
          body: "Why=\r\n, because\r\n---\r\n#{diff.gsub("\n", "\r\n")}",
          encoding: "quoted-printable",
        )
      expect(expect_the_same(wrapped).message).to eq("Why, because\n")
    end

    it "makes the same commit when only the --- line has one" do
      expect_the_same(email(body: "Why\n---=0D\n#{diff}", encoding: "quoted-printable"))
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

  describe "with several parts" do
    def parts(*parts, kind: "mixed")
      text = parts.map { |type, body| "--b\nContent-Type: #{type}\n\n#{body}" }.join
      email(body: "#{text}--b--\n", type: "multipart/#{kind}; boundary=b")
    end

    let(:plain) { ["text/plain; charset=UTF-8", "Why é\n---\n#{diff}"] }
    let(:html) { ["text/html; charset=UTF-8", "<p>Why</p>\n"] }

    it "makes the same commit of a patch that has no signature" do
      unsigned = ["text/plain; charset=UTF-8", "Why\n---\n#{diff.partition("-- \n").first}"]
      expect(expect_the_same(parts(unsigned)).shown_diff).to end_with("+a\n\n")
    end

    it "makes the same commit of a patch that is the only part" do
      expect_the_same(parts(plain))
      changed = plain.map { |text| text.sub("+a\n", "+a\rb\n") }
      expect(expect_the_same(parts(changed)).changes).to include("+a\rb\n".b)
    end

    it "makes the same commit of HTML after the text, and of HTML before it" do
      expect_the_same(parts(plain, html, kind: "alternative"))
      expect(expect_the_same(parts(html, plain)).message).to eq("<p>Why</p>\nWhy é\n")
    end

    it "makes the same commit of an email whose first part doesn't end with a line break" do
      body =
        "--b\nContent-Type: text/html\nContent-Transfer-Encoding: base64\n\n#{["<p>"].pack("m")}" \
          "--b\n\n---\n#{diff}--b--\n"
      raw = email(body: body, type: "multipart/mixed; boundary=b")
      expect(expect_the_same(raw).message).to eq("<p>\n")
    end

    it "isn't offered where git reads something else in the patch file" do
      first = "Content-Transfer-Encoding: base64\n\n#{["Why\n--"].pack("m")}"
      body = "--b\nContent-Type: text/html\n#{first}--b\n\n-\nMore\n---\n#{diff}--b--\n"
      raw = email(body: body, type: "multipart/mixed; boundary=b")
      expect(problem_with(raw)).to eq(:file)
    end

    it "makes the same commit with a file attached after it, which the page doesn't show" do
      image = ["\x89PNG\r\n\x1A\n\0\0IHDR"].pack("m")
      attached = ["image/png\nContent-Transfer-Encoding: base64", image]
      patch = expect_the_same(parts(plain, attached))
      expect(patch.changes).to include("\x89PNG\r\n\x1A\n\0\0IHDR".b)
      expect(patch.shown_diff).to eq(diff)
    end

    it "makes the same commit with a signature of it attached" do
      signature = ["application/pgp-signature", "-----BEGIN PGP SIGNATURE-----\n\niQ==\n"]
      patch = expect_the_same(parts(plain, signature, kind: "signed"))
      expect(patch.shown_diff).to end_with("iQ==\n\n")
    end

    it "isn't offered with a file that isn't text before it, which git reads as its message" do
      expect(problem_with(parts(["image/png", "\x89PNG\n"], plain))).to eq(:charset)
    end

    # The mail gem holds about a gigabyte to find the text in this email, and the
    # process keeps that memory to the end, so each program that a later spec starts
    # takes several times as long to start. It runs with the specs in Discourse.
    it "makes the same commit with hundreds of them inside each other", :after_push do
      nested = (1..500).map { |n| "--b#{n}\nContent-Type: multipart/mixed; boundary=b#{n + 1}\n\n" }
      raw =
        email(
          body: "#{nested.join}--b501\n\nWhy\n---\n#{diff}",
          type: "multipart/mixed; boundary=b1",
        )
      expect_the_same(raw)
    end
  end

  describe "with format=flowed" do
    let(:type) { "text/plain; charset=UTF-8; format=flowed" }

    it "makes the same commit of a patch that a mail program wrote so" do
      stuffed = "Why\n---\n#{diff.sub("2.54.0\n\n", "2.54.0\n")}".gsub(/^ /, "  ")
      expect(expect_the_same(email(body: stuffed, type: type)).shown_diff).to start_with(" a.txt")
    end

    it "makes the same commit, or the same failure, of a patch that a mail program didn't" do
      expect_the_same(email(type: type))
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

  describe "with bytes that aren't UTF-8" do
    it "isn't offered where a subject's aren't, and is where all of it makes one character" do
      expect(problem_with(email(subject: "[PATCH] =?UTF-8?Q?caf=E9?="))).to eq(:charset)
      expect(problem_with(email(subject: "[PATCH] caf\xE9"))).to eq(:charset)
      expect(expect_the_same(email(subject: "=?UTF-8?Q?=C3?= =?UTF-8?Q?=A9?=")).summary).to eq("é")
    end

    {
      "ISO-8859-1" => "caf\xE9 \xA0\n",
      "Shift_JIS" => "\x92\x83 \x83\x5C\n",
      "KOI8-R" => "\xDE\xC1\xCA\n",
      "UTF-16LE" => "\xFF\xFEa\0\r\0\n",
    }.each do |charset, letters|
      ["UTF-8", charset, "us-ascii", "x"].each do |label|
        it "makes the same commit of a diff in #{charset} labeled #{label}, or the same failure" do
          body = "Why\n---\n".b + diff.b.sub("+a\n".b) { "+".b + letters.b }
          raw = email(body: body, type: "text/plain; charset=#{label}")
          read = emailed(raw)
          if read.problem
            expect(read.problem).to eq(:unreadable)
            expect { GitMailinfo.read(raw) }.to raise_error(/git mailinfo failed/)
          else
            expect(expect_the_same(raw, read).changes).to include("+".b + letters.b)
          end
        end
      end
    end

    it "makes the same commit of a diff in one character set and a message in another" do
      latin = "text/plain; charset=iso-8859-1"
      expect(expect_the_same(email(body: "Zo\xEB\n---\n#{diff}".b, type: latin)).message).to eq(
        "Zoë\n",
      )
      changed = diff.b.sub("+a\n".b) { "+caf\xE9\n".b }
      utf8 = expect_the_same(email(body: "Zoë\n---\n".b + changed))
      expect([utf8.message, utf8.changes]).to match(["Zoë\n", include("+caf\xE9\n".b)])
      swapped = email(body: "Zo\xEB\n---\n".b + diff.sub("+a", "+é").b, type: latin)
      expect(expect_the_same(swapped).changes).to include("+é\n".b)
      koi = email(body: "\xC3\xC1\xCA\n---\n#{diff}".b, type: "text/plain; charset=KOI8-R")
      expect(expect_the_same(koi).message).to eq("цай\n")
    end

    {
      "quoted-printable Latin-1" => %w[ISO-8859-1 caf=E9 quoted-printable café],
      "ISO-2022-JP" => ["ISO-2022-JP", "\e$BCc\e(B", "7bit", "茶"],
      "UTF-7" => %w[UTF-7 caf+AOk- 7bit café],
      "UTF-8 that says it is Latin-1" => %w[ISO-8859-1 café 8bit cafÃ©],
    }.each do |what, (charset, text, encoding, read)|
      it "makes the same commit of a message in #{what}" do
        body = "#{text}\n---\n#{diff}"
        raw = email(body: body, type: "text/plain; charset=#{charset}", encoding: encoding)
        expect(expect_the_same(raw).message).to eq("#{read}\n")
      end
    end

    it "makes the same commit of a file in Latin-1 with CRLF line endings" do
      body = "Why\n---\n".b + diff.b.sub("+a\n".b) { "+caf\xE9\r\n".b }
      [%w[m base64], %w[M quoted-printable]].each do |as, encoding|
        patch = expect_the_same(email(body: [body].pack(as), encoding: encoding))
        expect(patch.changes).to include("+caf\xE9\r\n".b)
        expect(patch.shown_diff).to include("+caf\uFFFD\n")
      end
    end

    it "isn't offered in a charset that git doesn't know" do
      expect(problem_with(email(type: "text/plain; charset=x-none"))).to eq(:unreadable)
    end
  end

  it "makes the same commit of an email with a huge subject" do
    ["a" * 200_000, "#{"=?UTF-8?Q?a?= " * 20_000}x", "#{"[]" * 20_000} x"].each do |subject|
      expect_the_same(email(subject: subject))
    end
    expect_the_same(email(body: "Subject: a\n#{" b\n" * 10_000}\nWhy\n---\n#{diff}"))
  end

  describe "with a body made at random of lines that mean something to git" do
    lines = [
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
    ].freeze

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
