# frozen_string_literal: true

require_relative "child_process"

module GitPatches
  # Runs a program with the rights of this process, within limits, for a system
  # that has no Sandbox.
  class Unconfined
    # What becomes of a program: its Process::Status, or nil when its time was up,
    # and the bytes that it printed.
    Outcome = Data.define(:status, :output, :complaint)

    # platform: as Ruby names the one that this runs on. The program starts no other,
    # where it's Linux. On macOS, git is a program that looks for Git with others.
    def initialize(platform: RUBY_PLATFORM)
      @processes = { rlimit_nproc: 0 } if platform.include?("linux")
    end

    # command: the program's name, and its arguments.
    # environment: all that the program's environment has.
    # folder: the path of the folder that the program runs in, and writes in.
    # input: the path of the file that it reads.
    # seconds, bytes: the time that it may take, and how much it may write in a file.
    # Returns an Outcome.
    def run(command, environment:, folder:, input:, seconds:, bytes:)
      output, complaint = %w[output complaint].map { |name| File.join(folder, name) }
      files = { chdir: folder, in: input, out: output, err: complaint }
      limits = { rlimit_fsize: bytes, **@processes.to_h }
      options = { unsetenv_others: true, **files, **limits }
      status = ChildProcess.run(environment, *command, seconds: seconds, **options)
      Outcome.new(status: status, output: File.binread(output), complaint: File.binread(complaint))
    end
  end
end
