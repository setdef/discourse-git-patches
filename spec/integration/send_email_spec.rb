# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "../lib/fixture_email"

# Emails from the real git send-email, through Discourse and the patch file to
# git am, beside git am on the email as it was sent.
RSpec.describe Email::Receiver do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
  end

  def git(dir, *args, stdin: "")
    env = {
      "GIT_CONFIG_GLOBAL" => File::NULL,
      "GIT_CONFIG_NOSYSTEM" => "1",
      "GIT_COMMITTER_NAME" => "Cy Reviewer",
      "GIT_COMMITTER_EMAIL" => "cy@example.com",
    }
    output, status = Open3.capture2e(env, "git", "-C", dir, *args, stdin_data: stdin, binmode: true)
    raise "git #{args.first} failed:\n#{output}" unless status.success?
    output
  end

  # What git am makes of the file in a new repository.
  def commit_of(file)
    Dir.mktmpdir do |dir|
      git(dir, "init", "-q")
      git(dir, "commit", "-q", "--allow-empty", "--author=A <a@example.com>", "-m", "Start")
      git(dir, "am", "-q", stdin: file)
      git(dir, "log", "-1", "--format=%an <%ae>%n%ad%n%B%n%T", "-p", "--binary")
    end
  end

  def expect_commit_of(raw, post)
    patch = GitPatches::SavedPatch.of(post)
    expect(patch).not_to be_nil
    expect(commit_of(GitPatches::PatchFile.new(patch).to_s)).to eq(commit_of(raw))
  end

  # The post that Discourse makes of the email when nobody knows how it arrived.
  def queued(raw)
    text = raw.dup.force_encoding("UTF-8")
    text = text.encode("UTF-8", "ISO-8859-1") unless text.valid_encoding?
    Post.find(described_class.new(text, source: :handle_mail).process!.id)
  end

  %i[
    sent_other_author
    sent_long_line
    sent_binary
    sent_mbox_text
    sent_crlf
    sent_utf8
    sent_utf8_quoted
    sent_utf8_base64
    sent_latin1
    sent_latin1_quoted
  ].each do |fixture|
    it "takes #{fixture} from git send-email to the commit it was sent as" do
      raw = FixtureEmail.raw(fixture)
      expect_commit_of(raw, Post.find(FixtureEmail.receiver(raw).process!.id))
    end
  end

  %i[sent_utf8_quoted sent_utf8_base64 sent_latin1_quoted].each do |fixture|
    it "takes #{fixture} to the commit it was sent as, which no conversion can change" do
      raw = FixtureEmail.raw(fixture)
      expect_commit_of(raw, queued(raw))
    end
  end

  %i[sent_latin1 sent_utf8].each do |fixture|
    it "offers no commit of #{fixture} when nobody knows how it arrived" do
      post = queued(FixtureEmail.raw(fixture))
      expect(GitPatches::SavedPatch.problem_of(post)).to eq("converted")
    end
  end
end
