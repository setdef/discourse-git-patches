# frozen_string_literal: true

require "open3"
require_relative "quick_git"

# A repository in which git am makes a commit of an email.
class GitClone
  # git am and git commit start maintenance that detaches and outlives them. Over
  # thousands of emails, those processes add up to the limit of a container, and one
  # can still write in the folder when it's removed.
  ENVIRONMENT = {
    "GIT_CONFIG_COUNT" => "1",
    "GIT_CONFIG_KEY_0" => "maintenance.auto",
    "GIT_CONFIG_VALUE_0" => "false",
    "GIT_CONFIG_GLOBAL" => File::NULL,
    "GIT_CONFIG_NOSYSTEM" => "1",
    "GIT_AUTHOR_NAME" => "Cy Reviewer",
    "GIT_AUTHOR_EMAIL" => "cy@example.com",
    "GIT_AUTHOR_DATE" => "2026-01-01T00:00:00Z",
    "GIT_COMMITTER_NAME" => "Cy Reviewer",
    "GIT_COMMITTER_EMAIL" => "cy@example.com",
  }.freeze

  # Git couldn't do what a comparison rests on, so what became of an email is unknown.
  class Failed < StandardError
  end

  attr_reader :folder

  # folder: the path of an empty folder to make it in.
  # source: the path of a repository to clone, which stays as it is. By default, it has
  # one commit, named start.
  # capture: what runs git, and returns what it prints and its status.
  def initialize(folder, source: nil, capture: Open3.method(:capture2e))
    @folder = folder
    @capture = capture
    source ? clone(source) : start
  end

  # The author, the date, the message, and the tree of the commit that git am makes on
  # top of another, or nil where git am fails. Raises Failed.
  def commit_of(email, onto: "start")
    git("reset", "-q", "--hard", onto) || raise(Failed, "git reset failed in #{@folder}")
    return git("am", "--abort") && nil unless git("am", "-q", stdin: email)
    author, time, rest = git("log", "-1", "--format=%an <%ae>%n%at%n%T%n%B").split("\n", 3)
    [author, time.to_i > Time.now.to_i - 60 ? "now" : time, rest]
  end

  # Returns what Git prints, or nil where it fails. Raises Failed when something kills it.
  def git(*arguments, stdin: "")
    options = { stdin_data: stdin, chdir: @folder, binmode: true }
    output, status = @capture.call(ENVIRONMENT, "git", *arguments, **options)
    raise Failed, "git #{arguments.first}: #{status}" if status.signaled?
    output if status.success?
  end

  private

  def start
    git("init", "-q")
    git("config", "core.autocrlf", "false")
    File.write(File.join(@folder, "old"), "one\n")
    git("add", "-A")
    git("commit", "-q", "-m", "Start")
    git("branch", "start")
  end

  def clone(source)
    cloned = git("clone", "-q", "--shared", "--no-checkout", "--", File.expand_path(source), ".")
    raise "There is no repository at #{source}" unless cloned
  end
end
