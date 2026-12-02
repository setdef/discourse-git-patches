# frozen_string_literal: true

require "mail"
require_relative "../../../lib/git_patches/mail_reader"
require_relative "../fixture_email"

RSpec.describe GitPatches::MailReader do
  let(:body) { FixtureEmail.body(:single) }

  def email(body: self.body, type: "text/plain; charset=UTF-8", encoding: nil)
    transfer = encoding && "Content-Transfer-Encoding: #{encoding}\n"
    "From: Ada <ada@example.com>\nSubject: [PATCH] Greet\nContent-Type: #{type}\n#{transfer}\n#{body}"
  end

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
end
