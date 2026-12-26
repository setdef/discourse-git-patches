# frozen_string_literal: true

# A patch email that nobody sent: what git send-email writes, changed at random as
# mail programs, mailing lists, and people with something to hide change it.
class InventedEmail
  NAMES = [
    "Ivo Quill",
    "Żaneta",
    '"Quill, Ivo"',
    '"(Ivo)"',
    '"((Ivo))"',
    '"Ivo \"Ink\" Quill"',
    "Ivo (Ink) Quill",
    "(Ivo",
    "Ivo Quill Jr.",
    "'Ivo'",
    '"ivo@pots"',
    "=?UTF-8?Q?=C5=BBaneta?=",
    "=?UTF-8?Q?=28=C5=BBaneta=29?=",
    "=?ISO-8859-1?Q?Ren=E9?=",
    "=?UTF-8?Q?=3D=3FUTF-8=3FQ=3Fx=3F=3D?=",
    "=?UTF-8?Q?Ivo=0AQuill?=",
    "=?UTF-8?Q?=FF?=",
    "=?x-none?Q?Ivo?=",
    "Ivo " * 20,
    "☕",
    "",
    "Pots: Ivo;",
    'Ivo \\ Quill',
  ].freeze
  FROM = [
    "%s <ivo@example.com>",
    "%s <ivo@example.com>",
    "%s <ivo@example.com>",
    "ivo@example.com (%s)",
    "%s <ivo@example.com> (he/him)",
    "%s < ivo@example.com >",
    "%s <ivo@example.com>, Nell <nell@example.com>",
    "%s <ivo>",
    "<ivo>",
    "%s <ivo@pots@example.com>",
    "%s <ivo(q@example.com>",
    "ivo@example.com(%s)",
    "%s",
    "ivo@example.com",
    "%s <ivo@example.com",
    "%s <\"ivo q\"@example.com>",
    "%s<ivo@example.com>",
    "%s <<ivo@example.com>>",
    "%s <ivo@[192.0.2.1]>",
    "%s <@a.example:ivo@example.com>",
    "%s <mailto:ivo@example.com>",
    "%s <ivo@żółw.example>",
    "%s <ivo@example.com>,",
    "<ivo@example.com> %s",
    "ivo@example.com (%s (Ink) \\) Quill)",
    "ivo at example.com (%s)",
    "\"%s\n <ivo@example.com>",
    "%s\n <ivo@example.com>",
    "=?UTF-8?Q?=C5=BB_=3Civo=40example=2Ecom=3E?=",
  ].freeze
  SUBJECTS = [
    "[PATCH] Mend the pot",
    "[PATCH v2 2/3] Mend the pot",
    "Re: [PATCH] Mend the pot",
    "[pots] [PATCH] [lids] Mend  the\tpot",
    "Re: re: [PATCH",
    "[PATCH] =?UTF-8?Q?Mend_=E8=8C=B6?= =?UTF-8?Q?=C3?= =?UTF-8?Q?=A9?=",
    "=?UTF-8?B?W1BBVENIXSBNZW5k?=",
    "[PATCH] =?KOI8-R?Q?=DE=C1=CA?=",
    "[PATCH] =?UTF-8?Q?caf=E9?=",
    "[PATCH] =?UTF-8?Q?=0A=5Bx=5D_Mend?=",
    "=?UTF-8?Q?=0A=5Bx=5D_Mend?=",
    "[PATCH] =?UTF-8?Q?a=00b?=",
    "[PATCH] =?UTF-8?Q?unfinished",
    "[PATCH] \fMend",
    "[PATCH] Mend 茶",
    "[PATCH] Mend caf\xE9",
    "[PATCH] a #{"long " * 600}subject",
    "Mend",
    "",
    "\u00A0[PATCH] Mend",
    "Fwd: [PATCH] Mend",
    "[RFC PATCH] Mend",
    "[PATCH] =?windows-1252?Q?=93Mend=94?=",
    "[PATCH] =?utf-8?b?#{["茶"].pack("m0")}?=",
    "[PATCH] =?UTF-8?Q?Mend?==?UTF-8?Q?ed?=",
    "[PATCH] =?UTF-8?Q?me?=\n =?UTF-8?Q?nd?=",
    "[PATCH] =?UTF-8?X?x?= =?UTF-8*en?Q?x?= =?UTF-8?Q??= =?UTF-8?Q?=ZZ?=",
    "[PATCH] =?UTF-8?Q?a=0D=09=C2=A0b?=",
    "[PATCH] =?ISO-2022-JP?B?#{["茶".encode("ISO-2022-JP")].pack("m0")}?=",
    "[PATCH]\n Mend\n\tthe pot",
    "［PATCH］Mend",
  ].freeze
  DATES = [
    "Tue, 3 Nov 2026 10:00:00 +0000",
    "3 Nov 2026 10:00 +0100",
    "Tue, 3 Nov 2026 10:00:00 +0000 (UTC)",
    "2026-11-03T10:00:00Z",
    "=?UTF-8?Q?_Tue,_3_Nov_2026_10:00:00_+0000?=",
    "whenever",
    "",
    "Tue, 3 Nov 26 10:00:00 EST",
    "tue,  3 november 2026\n 10:00:00 Z",
    "@1793700000 +0100",
    "Tue, 3 Nov 2990 10:00:00 +9900",
    "Wed, 31 Dec 1969 00:00:00 +0000",
    "Fri, 30 Feb 2026 23:59:60 -0000",
  ].freeze
  TYPES = [
    "text/plain; charset=UTF-8",
    "text/plain; charset=us-ascii",
    "text/plain; charset=ISO-8859-1",
    "text/plain; charset=windows-1252",
    "text/plain; charset=KOI8-R",
    "text/plain; charset=ISO-2022-JP",
    "text/plain; charset=UTF-7",
    "text/plain; charset=x-none",
    "text/plain; charset=UTF-8; format=flowed",
    "text/plain; charset=UTF-8; format=flowed; delsp=yes",
    "text/plain",
    "TEXT/PLAIN; CHARSET=\"utf-8\"",
    "text/plain; charset",
    "text/plain; charset=",
    "text/plain; charset='UTF-8';",
    "text/plain; charset*=utf-8''UTF-8",
    "text/plain; charset=UTF-8; charset=KOI8-R",
    "text / plain (a) ; charset = UTF-8",
    "text/plain; charset=UTF-16",
    "text/plain; charset=unknown-8bit; name=\"a żółw.patch\"",
    "text/x-patch; charset=UTF-8",
    "text/markdown",
    "",
  ].freeze
  ENCODINGS = [
    "Quoted-Printable",
    "base64 (a)",
    '"base64"',
    " BASE64 ",
    "base64;",
    "8 bit",
    "",
  ].freeze
  # What a mail program, or a server, puts in place of what was written.
  REPLACED = {
    "\t" => "    ",
    /^ /n => "\u00A0",
    "'" => "\u2019",
    "&" => "&amp;",
    /^-/n => "- -",
    /^\./n => "..",
    /^From /n => ">From ",
    /^---$/n => "---  ",
    "\n" => "\r",
    /\n\z/n => "\r\r\n",
    /\n\n/n => "\n\n\n",
    /^index .*\n/n => "",
    /^diff --git (.*)$/n => "Index: a",
    / \| /n => "\t|",
    /^-- $/n => "--",
  }.freeze
  # What is put above a patch, and below it.
  AROUND = [
    ["\xEF\xBB\xBF", ""],
    ["[EXTERNAL] take care\n\n", ""],
    ["Notice: external sender\n\n", ""],
    ["```diff\n", "```\n"],
    ["On Monday Ivo wrote:\n\n-- >8 --\nSubject: Lids\n\n", ""],
    ["---------- Forwarded message ---------\nFrom: Nell <nell@example.com>\n\n", ""],
    [
      "-----BEGIN PGP SIGNED MESSAGE-----\nHash: SHA256\n\n",
      "-----BEGIN PGP SIGNATURE-----\n\nz\n",
    ],
    ["", "diff -u no such\n--- q\n+++ r\n"],
    ["", "\nEnvoyé de ma théière ☕\n"],
    ["", "\0\n"],
  ].freeze
  LINES = [
    "",
    "Because it leaks.",
    "    an example",
    "   ",
    "From: Nell Teak <nell@example.com>",
    "From: =?UTF-8?Q?=28Nell=29?= <nell@example.com>",
    "From:",
    "Subject: Lids first",
    " and pots",
    "Date: Mon, 2 Nov 2026 09:00:00 +0100",
    "[PATCH] Lids",
    "[PATCH]",
    ">From #{"0" * 40} Mon Sep 17 00:00:00 2001",
    "From ivo@example.com Mon Sep 17 00:00:00 2001",
    "From here on",
    "Content-Type: text/plain; charset=KOI8-R",
    "Message-ID: <a@example.com>",
    "---",
    "--- ",
    "--- x",
    "diff -u a b",
    "Index: x",
    "-- >8 --",
    "caf\u00E9 茶",
    "caf\xE9",
    "\xDE\xC1\xCA",
    "\e$BCc\e(B",
    "a=3D=",
    "=?UTF-8?Q?x?=",
    "\fpage",
    "a\rb",
    "a\0b",
    "trailing  ",
    "Signed-off-by: Ivo Quill <ivo@example.com>",
  ].freeze
  DIFFS = [
    ["new", "+a\n"],
    ["new", "+a=3D\n"],
    ["new", "+caf\u00E9 茶\n"],
    ["new", "+caf\xE9\n"],
    ["new", "+caf\xE9 =\r\n"],
    ["new", "+\x92\x83 \x83\x5C\n"],
    ["new", "+\xFF\xFEa\0\n"],
    ["new", "+a\0b\n"],
    ["old", "-one\n+tw\xF6\n"],
    ["new", "+a\r\n"],
    ["new", "+a\rb\n"],
    ["new", "+a\fb\e[1m\n"],
    ["new", "+From x\n"],
    ["new", "+--- x\n"],
    ["new", "+#{"long " * 400}\n"],
    ["new", "+a\n\\ No newline at end of file\n"],
    ["old", "-one\n+two\n"],
    ["old", "-one\n+two  \n"],
  ].freeze
  SIGNATURES = [
    "-- \n2.54.0\n\n",
    "-- \n2.54.0",
    "",
    "\n",
    "_____\npots list\npots@lists.example\n",
  ].freeze

  def self.diff((file, lines))
    stat = " #{file} | 1 +\n 1 file changed, 1 insertion(+)\n\n"
    stat += "diff --git a/#{file} b/#{file}\n"
    stat += "new file mode 100644\n--- /dev/null\n" if file == "new"
    stat += "--- a/old\n" if file == "old"
    "#{stat}+++ b/#{file}\n@@ #{file == "old" ? "-1 +1" : "-0,0 +1"} @@\n".b + lines.b
  end

  def initialize(random)
    @random = random
    @headers = {
      "From" => "Ivo Quill <ivo@example.com>",
      "Date" => DATES.first,
      "Subject" => SUBJECTS.first,
      "To" => "patches@example.com",
      "Message-ID" => "<1@example.com>",
      "MIME-Version" => "1.0",
      "Content-Type" => TYPES.first,
      "Content-Transfer-Encoding" => "8bit",
    }
    @body = "Because it leaks.\n---\n".b + self.class.diff(DIFFS.first) + SIGNATURES.first.b
    @before = @after = "".b
    random.rand(1..4).times { send(CHANGES.sample(random: random)) }
    encode
  end

  # The bytes of the email.
  def to_s
    head = @headers.map { |name, value| "#{spelled(name)}: ".b + value.b + "\n".b }.join
    text = @before + head + "\n".b + @body + @after
    @crlf ? text.gsub("\n".b) { "\r\n".b } : text
  end

  CHANGES = %i[
    change_author
    change_author
    change_subject
    change_subject
    change_date
    change_type
    change_message
    change_message
    change_message
    change_diff
    change_diff
    change_signature
    choose_encoding
    choose_encoding
    wrap_in_parts
    stuff_spaces
    wrap_lines
    strip_spaces
    use_crlf
    repeat_header
    drop_header
    add_list_headers
    add_mbox_line
    cut_end
    add_text_before
    quote
    replace
    put_around
    respell_headers
    trace
    miswrite_encoding
  ].freeze

  private

  def spelled(name) = @respell ? @respell.to_proc.call(name) : name

  def pick(list) = list.sample(random: @random)

  def change_author = @headers["From"] = format(pick(FROM), pick(NAMES))

  def change_subject = @headers["Subject"] = pick(SUBJECTS)

  def change_date = @headers["Date"] = pick(DATES)

  def change_type = @headers["Content-Type"] = pick(TYPES)

  def change_message
    lines = Array.new(@random.rand(1..5)) { pick(LINES).b }
    @body =
      "#{lines.join("\n".b)}\n".b + (@random.rand < 0.5 ? @body : @body.sub(/\A.*?^---$/nm, "---"))
  end

  def change_diff = @body = @body.sub(/(?<=^---\n).*/nm) { self.class.diff(pick(DIFFS)) }

  def change_signature = @body = @body.sub(/^-- $.*/nm) { pick(SIGNATURES) }

  def choose_encoding = @encoding = pick(%w[quoted-printable base64 base64 7bit x-none])

  def stuff_spaces
    @body = @body.gsub(/^ /n, "  ")
    @headers["Content-Type"] = pick(TYPES.grep(/flowed/))
  end

  def wrap_lines = @body = @body.gsub(/^(.{72}) /n, "\\1\n")

  def strip_spaces = @body = @body.gsub(/ +$/n, "")

  def use_crlf = @crlf = true

  def repeat_header
    name = pick(%w[From Subject Date Content-Type])
    @before +=
      "#{name}: ".b + pick([@headers[name], "Nell <nell@example.com>", "x"]).to_s.b + "\n".b
  end

  def drop_header = @headers.delete(pick(@headers.keys))

  def add_list_headers
    @headers["Subject"] = "[pots] #{@headers["Subject"]}".b
    @headers["List-Id"] = "<pots.lists.example>"
    @body += "_______\npots mailing list -- pots@lists.example\n".b
  end

  def add_mbox_line
    line = "From ivo@example.com Mon Sep 17 00:00:00 2001\n".b
    @before = line + @before
    @after += line + to_s if @random.rand < 0.3
  end

  def cut_end = @body = @body.byteslice(0, @body.bytesize - @random.rand(1..4))

  def add_text_before = @before = "\n \n".b + @before

  def quote = @body = @body.gsub(/^/n, "> ")

  def replace
    what, with = pick(REPLACED.to_a)
    @body = @body.gsub(what.is_a?(String) ? what.b : what) { with.b }
  end

  def put_around
    above, below = pick(AROUND)
    @body = above.b + @body + below.b
  end

  def respell_headers
    @respell = pick([:upcase, :downcase, ->(name) { "#{name} " }, ->(name) { "#{name}:" }])
  end

  def trace
    lines = ["Received: from a.example\n\tby b.example; Tue, 3 Nov 2026 10:00:00 +0000"]
    lines += [
      "X-Pot: \xE9\xFF",
      "Return-Path: <a@example.com>",
      "References: #{"<a@example.com>\n " * 50}<b>",
    ]
    @before += "#{pick(lines)}\n".b
  end

  # As quoted-printable, or base64, with what not every reader of mail takes.
  def miswrite_encoding
    @headers["Content-Transfer-Encoding"] = pick(ENCODINGS)
    quoted = [@body].pack("M")
    coded = [@body].pack("m")
    @body =
      pick(
        [
          quoted.gsub(/=\h\h/n, &:downcase),
          quoted.gsub("=\n", "=  \n"),
          quoted.gsub(/(?<!=)\n/n, " \n"),
          quoted.gsub(/(?<!=)\n/n, "=0D\n"),
          "#{quoted.chomp}=",
          "#{quoted}a=b=zz\n",
          [@body].pack("m0"),
          coded.delete("="),
          coded.gsub(/(.{20})/n, "\\1 "),
          "#{coded}\n_______\npots\n",
          "[notice]\n#{coded}",
          @body.lines.each_slice(9).map { |lines| [lines.join].pack("m") }.join,
        ],
      )
  end

  def encode
    return unless @encoding
    @headers["Content-Transfer-Encoding"] = @encoding
    @body =
      { "quoted-printable" => "M", "base64" => "m" }[@encoding].then do |as|
        as ? [pick([@body, @body.gsub("\n", "\r\n")])].pack(as) : @body
      end
  end

  def wrap_in_parts
    encode
    @encoding = nil
    type, transfer = @headers.values_at("Content-Type", "Content-Transfer-Encoding").map(&:to_s)
    text =
      "Content-Type: #{type}\nContent-Transfer-Encoding: #{transfer}\n\n".b + @body +
        pick(["", "\n"]).b
    html = "Content-Type: text/html; charset=UTF-8\n\n<p>Because it leaks.</p>\n".b
    coded = "Content-Type: text/html\nContent-Transfer-Encoding: base64\n\n#{["<p>a"].pack("m")}".b
    image =
      "Content-Type: image/png\nContent-Transfer-Encoding: base64\n\n#{["\x89PNG\0"].pack("m")}".b
    notes = "Content-Type: text/plain; name=a.txt\n\nNotes\n".b
    parts =
      pick(
        [
          [text],
          [text, html],
          [html, text],
          [coded, text],
          [text, image],
          [text, notes],
          [notes, text],
        ],
      )
    @headers["Content-Type"] = "multipart/#{pick(%w[mixed alternative signed])}; boundary=b"
    @headers.delete("Content-Transfer-Encoding")
    @body = parts.map { |part| "--b\n".b + part }.join + "--b--\n".b
  end
end
