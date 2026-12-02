# frozen_string_literal: true

require "open3"
require "tmpdir"

# What `git am` reads in an email file, from the two commands it reads email
# with: `git mailsplit` and `git mailinfo`. Neither needs a repository.
class GitMailinfo
  ENVIRONMENT = { "GIT_CONFIG_GLOBAL" => File::NULL, "GIT_CONFIG_NOSYSTEM" => "1" }.freeze

  # One commit as git reads it: its message has no blank line at either end, as
  # git am leaves it.
  Commit = Data.define(:author, :address, :date, :subject, :message, :patch)

  # Returns the commits that git am would make of the file.
  def self.read(file) = new(file).commits

  def initialize(file)
    @file = file
  end

  def commits
    Dir.mktmpdir do |dir|
      count = git(dir, "mailsplit", "-b", "-o.", stdin: @file).to_i
      (1..count).map { |number| commit(dir, format("%04d", number)) }
    end
  end

  private

  def commit(dir, name)
    stdin = File.binread(File.join(dir, name))
    info = git(dir, "mailinfo", "-u", "message", "patch", stdin: stdin)
    fields = info.split("\n").to_h { |line| line.partition(": ").values_at(0, 2) }
    Commit.new(
      author: fields["Author"].to_s,
      address: fields["Email"].to_s,
      date: fields["Date"].to_s,
      subject: fields["Subject"].to_s,
      message: without_blank_ends(read(dir, "message")),
      patch: File.binread(File.join(dir, "patch")).sub(/\A---[ \t]+$/, "---"),
    )
  end

  def read(dir, name) = File.read(File.join(dir, name), encoding: "UTF-8")

  def without_blank_ends(text)
    lines = text.lines.drop_while { |line| line.strip.empty? }
    lines.pop while lines.last&.strip&.empty?
    lines.join.chomp
  end

  def git(dir, *args, stdin:)
    output, error, status =
      Open3.capture3(ENVIRONMENT, "git", *args, stdin_data: stdin, chdir: dir, binmode: true)
    raise "git #{args.first} failed: #{error}" unless status.success?
    output.force_encoding(Encoding::UTF_8)
  end
end
