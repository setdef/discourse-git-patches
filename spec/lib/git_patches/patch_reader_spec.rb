# frozen_string_literal: true

require "tmpdir"
require_relative "../../../lib/git_patches/patch_reader"
require_relative "../fixture_email"
require_relative "../processor_time"

RSpec.describe GitPatches::PatchReader do
  let(:email) { FixtureEmail.raw(:single) }

  def read(raw = email, **program)
    described_class.new("Why", program: GitPatches::GitProgram.new(**program)).read(raw)
  end

  # Has Git be a program that does this.
  def read_with(script, **program)
    Dir.mktmpdir do |bin|
      File.write(File.join(bin, "git"), "#!/bin/sh\n#{script}\n", perm: 0o755)
      read(path: "#{bin}:#{ENV["PATH"]}", **program)
    end
  end

  # Other programs have files in the folder that everyone's temporary files go in.
  around do |example|
    before = ENV["TMPDIR"]
    Dir.mktmpdir do |folder|
      ENV["TMPDIR"] = folder
      example.run
      expect(Dir.children(folder)).to eq([])
    end
  ensure
    ENV["TMPDIR"] = before
  end

  it "offers a patch that Git reads the same in its file" do
    emailed = read
    expect([emailed.problem, emailed.error, emailed.offered]).to eq([nil, nil, emailed.patch])
    expect(emailed.patch).to have_attributes(
      subject: "[PATCH] Greet by name",
      summary: "Greet by name",
    )
  end

  it "offers one whatever bytes are in its changes" do
    changed = read(email.b.sub("+  \"Hello".b) { "+  \"\xE9\0".b })
    expect(changed.problem).to be_nil
    expect(changed.patch.changes).to include("+  \"\xE9\0".b)
  end

  it "says why it offers no other, and has the message that Git reads" do
    {
      charset: email.sub("A greeting", "A \xE9"),
      author: email.gsub("Ada Example <ada@example.com>", "Ada"),
      characters: email.sub("A greeting", "A\e greeting"),
    }.each do |problem, raw|
      emailed = read(raw)
      expect([emailed.problem, emailed.error, emailed.offered]).to eq([problem, nil, nil])
      expect(emailed.patch.commit_message).to start_with("Greet by name")
    end
  end

  it "has the message that it was given where Git reads no patch" do
    none = email.partition(/^---$/).first
    [email.sub("\n\n", "\nContent-Type: text/plain; charset=x-none\n\n"), none, "\n"].each do |raw|
      emailed = read(raw)
      expect([emailed.problem, emailed.error, emailed.offered]).to eq([:unreadable, nil, nil])
      expect(emailed.patch.commit_message).to eq("Why")
    end
  end

  # It has room for a machine ten times as slow.
  it "reads an email of 9 MB in less than 3 seconds of processor time" do
    long = email.sub("-- \n") { "#{"+#{"é" * 49}\n" * 90_000}-- \n" }
    emailed = nil
    expect(ProcessorTime.of { emailed = read(long) }).to be < 3
    expect(emailed.offered.changes.bytesize).to be > 9_000_000
  end

  it "reads no email that is too large to be a patch that Discourse can keep" do
    allow(GitPatches::GitEmail).to receive(:new)
    emailed = read(email + "a" * described_class::LIMIT)
    expect([emailed.problem, emailed.patch.commit_message]).to eq([:size, "Why"])
    expect(GitPatches::GitEmail).not_to have_received(:new)
  end

  it "reads an email of exactly the most bytes" do
    allow(GitPatches::GitEmail).to receive(:new).and_raise(GitPatches::GitEmail::Unreadable)
    emailed = read(email + "a" * (described_class::LIMIT - email.bytesize))
    expect(emailed.problem).to eq(:unreadable)
  end

  it "offers no patch that Git reads otherwise in its file" do
    emailed =
      read_with(
        '[ "$1" = mailsplit ] && cat >0001 && echo 1 && exit
      case $(cat) in *To:*) name=Ada ;; *) name=Eve ;; esac
      echo "Author: $name"; echo "Email: ada@example.com"
      echo Why >message; echo --- >changes',
        runner: GitPatches::Unconfined.new(platform: "arm64-darwin"),
      )
    expect([emailed.problem, emailed.offered]).to eq([:file, nil])
  end

  {
    "fails" => "exit 128",
    "crashes" => "kill -SEGV $$",
    "hangs" => "exec sleep 60",
    "writes without end" => "exec yes",
    "writes nothing" => "exit 0",
    "reads an email, and nothing in it" => '[ "$1" = mailsplit ] && : >0001 && echo 1; true',
  }.each do |what, script|
    it "has the message that it was given, and the error, with a Git that #{what}" do
      emailed = read_with(script, seconds: 0.5, bytes: 1_000_000)
      expect([emailed.problem, emailed.patch.commit_message]).to eq([:git, "Why"])
      expect(emailed.error).to be_a(StandardError)
    end
  end

  it "has the message that it was given, and the error, with no Git" do
    emailed = read(path: "/nowhere")
    expect([emailed.problem, emailed.patch.commit_message]).to eq([:git, "Why"])
    expect(emailed.error).to be_a(GitPatches::GitProgram::Failed)
  end

  { File => :binwrite, Dir => :mktmpdir }.each do |kind, method|
    it "has the message that it was given, and the error, with no room for a #{kind}" do
      allow(kind).to receive(method).and_raise(Errno::ENOSPC)
      emailed = read
      expect([emailed.problem, emailed.patch.commit_message]).to eq([:git, "Why"])
      expect(emailed.error.message).to include("No space left")
    end
  end
end
