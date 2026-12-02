# frozen_string_literal: true

require "tmpdir"
require_relative "../../../lib/git_patches/git_email"
require_relative "../quick_git"

RSpec.describe GitPatches::GitEmail do
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  let(:diff) { <<~DIFF }
     a.txt | 1 +
     1 file changed, 1 insertion(+)

    diff --git a/a.txt b/a.txt
    new file mode 100644
    --- /dev/null
    +++ b/a.txt
    @@ -0,0 +1 @@
    +a
  DIFF

  def email(body: "Why\n---\n#{diff}", subject: "[PATCH 2/3] Greet", **headers)
    given = headers.map { |name, value| "#{name.to_s.tr("_", "-")}: #{value}\n" }.join
    "From: Ada <ada@example.com>\nDate: Tue, 3 Nov 2026 10:00:00 +0000\n" \
      "Subject: #{subject}\n#{given}\n#{body}"
  end

  def git_email(text, **options)
    folder = File.join(@folder, (Dir.children(@folder).size + 1).to_s)
    described_class.new(text, folder: folder, **options)
  end

  def reading(...) = git_email(...).reading

  it "reads the author, the date, the subject, the message, and the changes" do
    expect(reading(email)).to have_attributes(
      name: "Ada",
      address: "ada@example.com",
      date: "Tue, 3 Nov 2026 10:00:00 +0000",
      subject: "Greet",
      message: "Why\n",
      changes: "---\n#{diff}",
    )
  end

  it "has the subject as it was sent, too" do
    expect(git_email(email).sent_subject).to eq("[PATCH 2/3] Greet")
    body = "[PATCH] Other\n\nWhy\n---\n#{diff}"
    expect(git_email(email(body: body)).sent_subject).to eq("[PATCH] Other\n")
  end

  it "reads an email with CRLF line endings, and one that starts with blank lines" do
    expect(reading(email.gsub("\n", "\r\n"))).to eq(reading("\n\n#{email}"))
  end

  it "reads the bytes that it is given" do
    latin = email(Content_Type: "text/plain; charset=iso-8859-1").b.sub("Why", "Zo\xEB")
    expect(reading(latin)).to have_attributes(message: "Zoë\n")
  end

  it "says whether the text that Git reads is UTF-8, the subject as it was sent included" do
    expect(git_email(email)).to be_text
    expect(git_email(email.b.sub("+a\n", "+\xEB\n"))).to be_text
    expect(git_email(email.b.sub("Why\n", "\xEB\n"))).not_to be_text
    expect(git_email(email(subject: "[\xEB] Greet".b))).not_to be_text
  end

  it "leaves the CRLF that an encoded file has" do
    body = "Why\n---\n#{diff.gsub("=", "=3D").sub("+a\n", "+a=0D\n")}"
    expect(
      reading(email(body: body, Content_Transfer_Encoding: "quoted-printable")).changes,
    ).to end_with("\n+a\r\n")
  end

  it "reads every part, the first of them first" do
    parts = "--b\nContent-Type: text/html\n\n<p>Why</p>\n--b\n\nWhy\n---\n#{diff}--b--\n"
    expect(
      reading(email(body: parts, Content_Type: "multipart/mixed; boundary=b")),
    ).to have_attributes(message: "<p>Why</p>\nWhy\n", changes: "---\n#{diff}\n")
  end

  def unreadable(message) = raise_error(described_class::Unreadable, message)

  it "is unreadable when it is empty, or has two messages with an mbox line each" do
    expect { reading("\n") }.to unreadable("Git reads 0 emails in it")
    line = "From ada@example.com Mon Sep 17 00:00:00 2001\n"
    expect { reading("#{line}#{email}#{line}#{email}") }.to unreadable("Git reads 2 emails in it")
    expect(reading("#{line}#{email}").message).to eq("Why\n")
  end

  it "says how many emails Git reads in it, when that is more than nine" do
    line = "From ada@example.com Mon Sep 17 00:00:00 2001\n"
    expect { reading("#{line}#{email}" * 10) }.to unreadable("Git reads 10 emails in it")
  end

  it "is unreadable when Git reads no patch in it" do
    expect { reading(email(body: "Hello\n")) }.to unreadable("Git reads no patch in it")
  end

  it "is unreadable when Git knows none of its charset" do
    expect { reading(email(Content_Type: "text/plain; charset=x-none")) }.to unreadable(
      /cannot convert from x-none to UTF-8/,
    )
  end

  it "fails when Git does, or writes less than it should" do
    failed = raise_error(GitPatches::GitProgram::Failed)
    program = GitPatches::GitProgram.new(path: @folder)
    expect { git_email(email, program: program).reading }.to failed
    ["exit 0", ": >0001; echo 1"].each do |script|
      File.write(File.join(@folder, "git"), "#!/bin/sh\n#{script}\n", perm: 0o755)
      expect { git_email(email, program: program).reading }.to failed
    end
  end

  it "says that Git gave no number when mailsplit prints none" do
    program = GitPatches::GitProgram.new(path: @folder)
    ["exit 0", "echo many", "echo x1", "echo 1x", "printf '1\\nx\\n'"].each do |script|
      File.write(File.join(@folder, "git"), "#!/bin/sh\n#{script}\n", perm: 0o755)
      expect { git_email(email, program: program).reading }.to raise_error(
        GitPatches::GitProgram::Failed,
        "git mailsplit gave no number",
      )
    end
  end
end
