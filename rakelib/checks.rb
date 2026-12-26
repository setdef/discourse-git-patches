# frozen_string_literal: true

require "fileutils"
require "open3"

module ProjectChecks
  # A command that checks one thing about this repository. It writes as it runs.
  class Check
    # What became of a run of a check.
    # output: what it has yet to print.
    Outcome = Data.define(:name, :passed, :seconds, :output)

    # What a contributor calls it.
    attr_reader :name

    # command: the program and its arguments.
    # folder: the one that it runs in.
    # environment: the variables that it has besides those of this process.
    # discard: a path in the folder, which is removed before each run.
    def initialize(name, command, folder:, environment: {}, discard: nil)
      @name = name
      @command = command
      @folder = folder
      @environment = environment
      @discard = discard
    end

    # Runs it, and returns its Outcome.
    def run
      print title
      $stdout.flush
      outcome { [system(@environment, *@command, chdir: @folder) == true, ""] }
    end

    private

    def title = "== #{name}: #{@command.first(6).join(" ")}\n"

    def outcome
      FileUtils.rm_rf(File.join(@folder, @discard)) if @discard
      started = clock
      passed, output = yield
      Outcome.new(name, passed, clock - started, output)
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  # A quality gate, which every change passes with no error and no warning, so what
  # its command writes on standard error fails it. It prints nothing itself, so that
  # gates can run at once.
  class Gate < Check
    # progress: matches the lines that the command writes on standard error to say
    # how far it is, which are no warnings. By default, none does.
    def initialize(name, command, progress: /(?!)/, **options)
      super(name, command, **options)
      @progress = progress
    end

    # Runs it, and returns its Outcome, which has what the command wrote.
    def run
      outcome do
        output, complaint, status =
          Open3.capture3(@environment, *@command, chdir: @folder, binmode: true)
        [status.success? && complaint.lines.grep_v(@progress).empty?, title.b + output + complaint]
      end
    end
  end

  # Checks that are run together. Each runs, whatever becomes of the others, and the
  # run aborts when one failed, naming those that did.
  class Checks
    def initialize(checks)
      @checks = checks
    end

    # Returns the name of each.
    def names = @checks.map(&:name)

    # Returns the checks.
    def to_a = @checks.dup

    # Returns those that have these names, or all of them for no name. Aborts for a
    # name that none has.
    def only(wanted)
      unknown = wanted - names
      abort "There is no check named #{unknown.join(", ")}" if unknown.any?
      return self if wanted.empty?
      Checks.new(@checks.select { |check| wanted.include?(check.name) })
    end

    # Runs each in turn, and reports on them.
    def one_after_another
      report(@checks.map { |check| shown(check.run) })
    end

    # Runs them all at once, and reports on them in their order. Only for gates, which
    # print nothing as they run.
    def at_once
      running = @checks.map { |check| Thread.new { check.run } }
      report(running.map { |thread| shown(thread.value) })
    end

    private

    def shown(outcome) = outcome.tap { print outcome.output }

    def report(outcomes)
      puts
      outcomes.each do |outcome|
        verdict = outcome.passed ? "ok" : "FAIL"
        puts format("%-5s%7.1f s  %s", verdict, outcome.seconds, outcome.name)
      end
      failed = outcomes.reject(&:passed).map(&:name)
      $stdout.flush
      abort "Failed: #{failed.join(", ")}" if failed.any?
    end
  end
end
