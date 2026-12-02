# frozen_string_literal: true

require_relative "unconfined"

module GitPatches
  # Runs Git's programs on files that a stranger wrote.
  class GitProgram
    # Git can't read the file.
    class Refused < StandardError
    end

    # Git gave nothing that can be used.
    class Failed < StandardError
    end

    # The time that all the programs that one of these runs may take. Discourse keeps
    # an email from being received twice at once for a minute.
    SECONDS = 20

    # The size of the largest file that a program may write.
    BYTES = 64 * 1024 * 1024
    COMPLAINT = 500
    private_constant :COMPLAINT

    class << self
      # What runs the programs: an Unconfined, or a Sandbox.
      attr_accessor :runner
    end
    self.runner = Unconfined.new

    # path: where to look for Git.
    # seconds, bytes: in place of SECONDS and BYTES.
    def initialize(path: ENV["PATH"], seconds: SECONDS, bytes: BYTES, runner: self.class.runner)
      @path = path
      @deadline = now + seconds
      @bytes = bytes
      @runner = runner
    end

    # arguments: the program's name, and its arguments.
    # folder: the path of a folder of the program's own.
    # input: the path of the file that it reads.
    # Returns the bytes that it prints. Raises Refused or Failed.
    def run(*arguments, folder:, input:)
      name = "git #{arguments.first}"
      seconds = @deadline - now
      outcome = outcome_of(arguments, folder, input, seconds) if seconds.positive?
      raise Failed, "#{name} took too long" unless outcome&.status
      return outcome.output.b if outcome.status.success?
      problem =
        "#{name}: #{outcome.status}: #{outcome.complaint.byteslice(0, COMPLAINT).scrub.strip}"
      raise outcome.status.exitstatus == 1 ? Refused : Failed, problem
    end

    private

    def outcome_of(arguments, folder, input, seconds)
      @runner.run(
        ["git", *arguments],
        environment: environment(folder),
        folder: folder,
        input: input,
        seconds: seconds,
        bytes: @bytes,
      )
    rescue SystemCallError => e
      raise Failed, e.message
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # Git looks for a repository in the folder, and in none above it.
    def environment(folder)
      {
        "PATH" => @path,
        "GIT_CONFIG_NOSYSTEM" => "1",
        "GIT_CEILING_DIRECTORIES" => File.dirname(folder),
      }
    end
  end
end
