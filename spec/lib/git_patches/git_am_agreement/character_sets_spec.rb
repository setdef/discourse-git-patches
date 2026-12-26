# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for a character set" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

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
end
