# frozen_string_literal: true

require_relative "../../git_am_agreement"

RSpec.describe "git am on a patch file, for several parts and format=flowed" do # rubocop:disable RSpec/DescribeClass
  include_context "for an email with a patch"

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
end
