# frozen_string_literal: true

require "fileutils"
require "rbconfig"
require_relative "invented_commit"

# Commits, as the emails that git send-email makes of them.
class SentCommits
  # A program that git send-email hands each email to.
  KEEPER = "File.binwrite(ARGV.fetch(0), $stdin.binmode.read)"
  SEND = %w[send-email --quiet --confirm=never --suppress-cc=all --to=patches@example.com].freeze

  # Whether the Git that runs here has git send-email.
  def self.possible?
    File.exist?(File.join(IO.popen(%w[git --exec-path], &:read).chomp, "git-send-email"))
  end

  # clone: a GitClone.
  # folder: the path of a folder to keep an email in.
  def initialize(clone, folder)
    @clone = clone
    @email = File.join(folder, "email")
    @keeper = File.join(folder, "keep.rb")
    File.write(@keeper, KEEPER)
  end

  # Returns the bytes of the email that an InventedCommit is sent as, and the commit
  # that it was made on, or nothing where Git makes or sends none.
  def invented(commit)
    @clone.git("reset", "-q", "--hard", "start")
    write(commit.change.before)
    onto = commit("Start")
    commit.change.before.each_key { |path| FileUtils.rm(path_of(path)) }
    write(commit.change.after)
    made = commit(commit.message, "--author=#{commit.author}")
    bytes = email_of(made, *commit.options, charset: commit.charset) if made
    [bytes, onto] if bytes
  end

  # Returns the bytes of the email that a commit is sent as, or nil where Git sends none.
  def email_of(commit, *options, charset: "UTF-8")
    FileUtils.rm_f(@email)
    sendmail = "--sendmail-cmd=\"#{RbConfig.ruby}\" \"#{@keeper}\" \"#{@email}\""
    @clone.git("-c", "i18n.logOutputEncoding=#{charset}", *SEND, sendmail, *options, "-1", commit)
    File.binread(@email) if File.exist?(@email)
  end

  private

  def commit(message, *options)
    @clone.git("add", "-A")
    options = ["--allow-empty", "--cleanup=verbatim", *options, "-F", "-"]
    @clone.git("commit", "-q", *options, stdin: message) && @clone.git("rev-parse", "HEAD").chomp
  end

  def write(files)
    files.each do |path, text|
      FileUtils.mkdir_p(File.dirname(path_of(path)))
      File.binwrite(path_of(path), text)
    end
  end

  def path_of(path) = File.join(@clone.folder, path)
end
