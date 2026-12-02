# frozen_string_literal: true

require "mail"
require_relative "../../../lib/git_patches/mail_reader"
require_relative "../fixture_email"
require_relative "../memory_redis"

RSpec.describe GitPatches::MailReader do
  let(:body) { FixtureEmail.body(:single) }

  def email(body: self.body, type: "text/plain; charset=UTF-8", encoding: nil)
    transfer = encoding && "Content-Transfer-Encoding: #{encoding}\n"
    "From: Ada <ada@example.com>\nSubject: [PATCH] Greet\nContent-Type: #{type}\n#{transfer}\n#{body}"
  end

  def arrival(bytes, **how) = GitPatches::Arrival.new(bytes: bytes, **how)

  def problem_with(...) = described_class.read(...)&.problem

  it "reads the patch in an email" do
    emailed = described_class.read(email)
    expect([emailed.problem, emailed.patch.summary]).to eq([nil, "Greet"])
    expect(described_class.patch(email)).to eq(emailed.patch)
    expect(described_class.patch(email.sub("Ada <ada@example.com>", "Ada"))).to be_nil
    expect(described_class.patch(FixtureEmail.raw(:reply))).to be_nil
  end

  it "finds a patch in any encoding, with any line endings, and with a mail program's spaces" do
    [
      email(body: [body].pack("m"), encoding: "base64"),
      email(body: [body.gsub("\n", "\r\n")].pack("m"), encoding: "base64"),
      email(body: [body].pack("M"), encoding: "quoted-printable"),
      email.gsub("\n", "\r\n"),
      email(body: body.gsub(/^ /, "  "), type: "text/plain; format=flowed"),
      email.sub(/^Content-Type.*\n/, ""),
    ].each { |raw| expect(described_class.read(raw)).not_to be_nil }
  end

  it "finds a patch in the text of an email that has other parts" do
    parts =
      "--b\nContent-Type: text/html\n\n<p>a</p>\n--b\nContent-Type: text/plain\n\n#{body}--b--\n"
    expect(
      described_class.patch(email(body: parts, type: "multipart/mixed; boundary=b")),
    ).not_to be_nil
  end

  def expect_no_program
    allow(Process).to receive(:spawn)
    yield
    expect(Process).not_to have_received(:spawn)
  end

  it "starts no program for an email that has no patch in its plain text" do
    raws = [FixtureEmail.raw(:cover_letter), FixtureEmail.raw(:reply)]
    raws << email(type: "text/html") << email(body: "Hello\n")
    html = "--b\nContent-Type: text/html\n\n#{body}--b--\n"
    raws << email(body: html, type: "multipart/mixed; boundary=b")
    expect_no_program { expect(raws.map { |raw| described_class.read(raw) }).to all(be_nil) }
  end

  it "has the message of a patch that Git can't read" do
    emailed = described_class.read(email(type: "text/plain; charset=x-none"))
    expect(emailed.problem).to eq(:unreadable)
    expect(emailed.patch.commit_message).to start_with("A greeting reads warmer")
  end

  describe "with an email that Discourse may have converted" do
    let(:sent) { email.b.sub("Hello", "caf\xE9") }
    let(:converted) { sent.dup.force_encoding("ISO-8859-1").encode("UTF-8") }

    it "offers no patch, starts no program, and has the message" do
      expect_no_program do
        emailed = described_class.read(converted)
        expect(emailed.problem).to eq(:converted)
        expect(emailed.patch.commit_message).to include("A greeting reads warmer")
      end
    end

    it "has Git read the bytes that arrived, where the plugin was given them" do
      expect(described_class.patch(converted, arrival(sent)).changes).to include("caf\xE9".b)
      latin = email(type: "text/plain; charset=iso-8859-1").b.sub("warmer", "caf\xE9")
      text = latin.dup.force_encoding("ISO-8859-1").encode("UTF-8")
      expect(described_class.patch(text, arrival(latin)).message).to start_with(
        "A greeting reads café",
      )
    end

    it "offers one that is known to be as it arrived, and no other" do
      honest = email(body: body.sub("warmer", "café"))
      expect(problem_with(honest)).to eq(:converted)
      expect(problem_with(honest, arrival(honest.b, source: :pop3_poll))).to be_nil
      delivered = GitPatches::DeliveredEmails.new(MemoryRedis.new)
      how = { source: :handle_mail, delivered: delivered }
      expect(problem_with(honest, arrival(honest, **how))).to eq(:converted)
      delivered.add(honest)
      expect(problem_with(honest, arrival(honest, **how))).to be_nil
      delivered.add(sent)
      patch = described_class.patch(converted, arrival(converted, **how))
      expect(patch.changes).to include("caf\xE9".b)
    end

    it "offers no patch, and has the error, when what is known of emails can't be read" do
      delivered = GitPatches::DeliveredEmails.new(nil)
      honest = email(body: body.sub("warmer", "café"))
      emailed =
        described_class.read(honest, arrival(honest, source: :handle_mail, delivered: delivered))
      expect(emailed.problem).to eq(:converted)
      expect(emailed.error).to be_a(GitPatches::DeliveredEmails::Failed)
      expect(emailed.patch.commit_message).to include("A greeting reads café")
    end
  end
end
