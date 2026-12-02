# frozen_string_literal: true

require "discourse/safe_exec"
require_relative "git_program"

module GitPatches
  # Runs a program as Discourse runs the ones that read images: it can read the
  # system's programs, write in one folder, and reach nothing else.
  #
  # Discourse::SafeExec has no way to give a program a file to read, which git
  # mailinfo needs, and where the system has no Landlock it sets no limits, so this
  # goes to the library that it uses.
  class Sandbox
    # Git opens it as it starts.
    NULL = File::NULL
    MEMORY = 1024 * 1024 * 1024
    FILES = 64
    private_constant :NULL, :MEMORY, :FILES

    # Whether the system has Landlock.
    def self.supported? = ::Landlock.supported?

    # Takes and returns what Unconfined#run does.
    #
    # The library kills what it starts when the time is up, and not when something
    # stops the thread that waits, so that has to wait as well.
    def run(command, environment:, folder:, input:, seconds:, bytes:)
      options = { **reach(folder, environment["PATH"]), **limits(seconds, bytes) }
      options.update(env: environment, unsetenv_others: true, chdir: folder)
      Thread.handle_interrupt(Object => :never) do
        outcome_of(::Landlock.capture(command, stdin: text_in(input), **options))
      end
    rescue ::Landlock::Error => e
      raise GitProgram::Failed, e.message
    end

    private

    # The library would convert bytes that aren't in the encoding that it writes.
    def text_in(input) = File.binread(input).force_encoding(Encoding.default_external)

    def reach(folder, path)
      {
        write: [folder, NULL],
        execute: [*Discourse::SafeExec.default_execute_paths, *folders_in(path)],
        seccomp_deny_network: true,
        seccomp_deny_child_processes: true,
      }
    end

    def limits(seconds, bytes)
      rlimits = {
        cpu_seconds: seconds.ceil,
        file_size_bytes: bytes,
        memory_bytes: MEMORY,
        open_files: FILES,
      }
      { timeout: seconds, max_output_bytes: bytes, rlimits: rlimits }
    end

    def outcome_of(result)
      status = result.status unless result.timed_out?
      Unconfined::Outcome.new(status: status, output: result.stdout, complaint: result.stderr)
    end

    def folders_in(path)
      Discourse::SafeExec.existing_paths(path.to_s.split(File::PATH_SEPARATOR))
    end
  end
end
