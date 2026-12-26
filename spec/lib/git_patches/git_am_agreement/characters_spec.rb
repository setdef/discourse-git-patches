# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for control characters and line endings" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

  ["\u0080", "\u0085", "\u009B2K", "\u009F"].each do |control|
    it "isn't offered for an email with #{control.inspect}, where a terminal would print it" do
      expect(problem_with(email(subject: "[PATCH] Greet#{control}"))).to eq(:characters)
      expect(problem_with(email(body: "Why#{control}\n---\n#{diff}"))).to eq(:characters)
    end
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
end
