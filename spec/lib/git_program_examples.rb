# frozen_string_literal: true

require "fileutils"
require "timeout"
require "tmpdir"
require_relative "quick_git"

# What a GitProgram does, whatever its runner is: `runner` has to be one.
RSpec.shared_examples "a runner of Git's programs" do
  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      @started = now
      File.write(input, "Greet\n")
      example.run
    end
  end

  let(:input) { File.join(@folder, "input") }

  def run(*arguments, **options)
    GitPatches::GitProgram.new(runner: runner, **options).run(
      *arguments,
      folder: @folder,
      input: input,
    )
  end

  # Puts a shell script named git on the path, and runs it. The script uses only what the
  # shell has built in, or execs a program, because a runner may let it start no other
  # process, and on Linux no thread either, which Ruby needs.
  def run_script(code, **options)
    bin = File.join(@folder, "bin")
    FileUtils.mkdir_p(bin)
    File.write(File.join(bin, "git"), "#!/bin/sh\n#{code}\n", perm: 0o755)
    run("x", path: "#{bin}:#{ENV["PATH"]}", **options)
  end

  # Runs the code a number of times, or for 5 seconds of processor time, whichever ends
  # first, so that a program that nothing stops ends by itself, soon enough that a mutant
  # which stops nothing still fails its spec before pym's limit, however busy the
  # machine. A program that writes 64 KiB each time writes 128 MiB at most. A runner's own
  # limit may be lower, and the shell then keeps it.
  def repeat(code, times: 20_000_000) =
    "ulimit -t 5 2>/dev/null; i=0; while [ $i -lt #{times} ]; do #{code}; i=$((i + 1)); done"

  def failure(message) = raise_error(GitPatches::GitProgram::Failed, message)

  # Seconds that a machine may take to do what an example waits for, before the
  # example fails: far more than a busy machine needs, and fewer than the programs that
  # sleep below last.
  def longest = 60

  it "returns what the program prints, given a file for its input and a folder to be in" do
    expect(run("stripspace")).to eq("Greet\n")
    program = %(while IFS= read -r line; do echo "$line"; done; pwd -P; printf %s "$*")
    expect(run_script(program)).to eq("Greet\n#{File.realpath(@folder)}\nx")
  end

  it "looks for Git where this process does" do
    bin = File.join(@folder, "bin")
    Dir.mkdir(bin)
    File.write(File.join(bin, "git"), "#!/bin/sh\necho \"$PATH\"\n", perm: 0o755)
    before = ENV["PATH"]
    ENV["PATH"] = "#{bin}:#{before}"
    expect(run("x")).to eq("#{bin}:#{before}\n")
  ensure
    ENV["PATH"] = before
  end

  it "returns bytes" do
    File.binwrite(input, "\xFF\n")
    expect(run("stripspace")).to eq("\xFF\n".b)
  end

  it "gives the program an environment of its own, and no configuration" do
    set = { "GIT_CONFIG_COUNT" => "1", "GIT_CONFIG_KEY_0" => "a.b", "GIT_CONFIG_VALUE_0" => "c" }
    home = File.join(@folder, "home")
    File.write(File.join(Dir.mkdir(home) && home, ".gitconfig"), "[a]\n\tb = d\n")
    xdg = File.join(@folder, "xdg")
    FileUtils.mkdir_p(File.join(xdg, "git"))
    File.write(File.join(xdg, "git", "config"), "[a]\n\tb = f\n")
    system("git", "init", "-q", @folder, exception: true)
    File.write(File.join(@folder, ".git", "config"), "[a]\n\tb = e\n", mode: "a")
    before = ENV.to_h
    ENV.update(set.merge("HOME" => home, "XDG_CONFIG_HOME" => xdg))
    inside = File.join(@folder, "inside")
    Dir.mkdir(inside)
    expect(
      GitPatches::GitProgram.new(runner: runner).run(
        "config",
        "--list",
        folder: inside,
        input: input,
      ),
    ).to eq("")
    expect(run_script('printf %s "${GIT_CONFIG_COUNT-none}"')).to eq("none")
  ensure
    ENV.replace(before)
  end

  it "gives the program no configuration of the system's" do
    expect { run("var", "GIT_CONFIG_SYSTEM") }.to raise_error(GitPatches::GitProgram::Refused)
  end

  it "says that a program it was given can't read its input, where Git exits with 1" do
    expect { run_script("echo cannot convert >&2; exit 1") }.to raise_error(
      GitPatches::GitProgram::Refused,
      /\Agit x: .* exit 1: cannot convert\z/,
    )
  end

  describe "with a Git that gives nothing that can be used" do
    it "fails for one that is missing" do
      expect { run("x", path: @folder) }.to failure(/No such file|exit 127/)
    end

    it "fails for one that fails, and says what it says" do
      expect { run_script("echo fatal: no >&2; exit 128") }.to failure(
        /git x: .*exit 128: fatal: no/,
      )
    end

    it "fails for one that is given what it doesn't know, and names the program" do
      expect { run("stripspace", "--x") }.to failure(/\Agit stripspace: .*exit 129: error: unknown/)
    end

    it "fails for one that crashes" do
      expect { run_script("kill -SEGV $$") }.to failure(/SIGSEGV/)
    end

    it "fails for one that hangs, once its time is up" do
      expect {
        run_script("while read -r line; do :; done; exec sleep 120", seconds: 0.5)
      }.to failure(/took too long/)
      expect(now - @started).to be_between(0.5, longest)
    end

    it "fails for one that writes without end" do
      expect {
        run_script(repeat("printf %065536d 0", times: 2_000), bytes: 1_000_000, seconds: longest)
      }.to failure(/SIGXFSZ|exceeded/)
    end

    it "fails for one that writes a file without end, and leaves the file within its size" do
      program = "exec >grown; #{repeat("printf %065536d 0", times: 2_000)}"
      expect { run_script(program, bytes: 1_000_000, seconds: longest) }.to failure(
        /SIGXFSZ|exceeded/,
      )
      expect(File.size(File.join(@folder, "grown"))).to be <= 1_000_000
    end

    it "fails for one that says why without end" do
      expect {
        run_script(
          repeat("printf %065536d 0 >&2", times: 2_000),
          bytes: 1_000_000,
          seconds: longest,
        )
      }.to failure(/\A.{,600}\z/m)
    end

    it "fails for one that comes after others have taken the time" do
      program = GitPatches::GitProgram.new(runner: runner, seconds: 0.5)
      made = now
      Thread.pass until now > made + 0.5
      expect { program.run("stripspace", folder: @folder, input: input) }.to failure(/too long/)
    end

    it "fails for one that uses its time without end" do
      expect { run_script(repeat(":"), seconds: 1) }.to failure(/SIGXCPU|SIGKILL|took too long/)
      expect(now - @started).to be < longest
    end
  end

  def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  describe "what it leaves running" do
    # Starts another, which lasts, where it may, and writes the ID of one that does.
    let(:lasting) { "echo $$ >child; sleep 120 & echo $! >child; : >ready" }

    # Runs the script, which writes ready once it has got as far as these examples
    # need, with more time at each try until it does. Returns what the last run raised,
    # or nil. A program that gets less time than a busy machine takes to start it is
    # stopped before it has left anything to look for.
    def run_until_ready(code, seconds: 0.5)
      ready = File.join(@folder, "ready")
      loop do
        FileUtils.rm_f(ready)
        error = failure_of { run_script(code, seconds: seconds) }
        return error if File.exist?(ready) || seconds > longest
        seconds *= 2
      end
    end

    def failure_of
      yield
      nil
    rescue GitPatches::GitProgram::Failed => e
      e
    end

    def gone?(pid)
      Process.kill(0, pid)
      false
    rescue Errno::ESRCH
      true
    end

    # Whether it ended, and its parent has yet to wait for it, which Linux says. In a
    # container, whoever gets a process that its parent left may wait for none. Linux
    # says ESRCH where the process goes between opening the file and reading it.
    def ended?(pid)
      File.read("/proc/#{pid}/stat").match?(/\) Z /)
    rescue Errno::ENOENT, Errno::ESRCH
      false
    end

    def child = Integer(File.read(File.join(@folder, "child")))

    def expect_gone = Timeout.timeout(longest) { sleep 0.01 until gone?(child) }

    # A child that ended, and that nobody waited for, isn't gone.
    ["true", "exit 1", "exit 128", "kill -SEGV $$"].each do |ending|
      it "is nothing of a program that ended with #{ending}" do
        begin
          run_script("echo $$ >child; #{ending}")
        rescue GitPatches::GitProgram::Refused, GitPatches::GitProgram::Failed
          nil
        end
        expect_gone
      end
    end

    it "is nothing that a program started and left, though it ended" do
      run_until_ready(lasting)
      Timeout.timeout(longest) { sleep 0.01 until gone?(child) || ended?(child) }
    end

    it "is nothing of a program whose time is up" do
      error = run_until_ready("echo $$ >child; : >ready; #{repeat(":")}")
      expect(error&.message).to match(/took too long|SIGXCPU|SIGKILL/)
      expect_gone
    end

    # Runs the script in a thread, and stops the thread once the script has written child,
    # with more time at each try until it writes child before its time is up. A runner may
    # let the thread stop only when the program's time is up, so the program gets as little
    # time as a busy machine allows.
    def stop_while_running(code, seconds: 0.5)
      written = File.join(@folder, "child")
      loop do
        FileUtils.rm_f(written)
        waiting = Thread.new { failure_of { run_script(code, seconds: seconds) } }
        sleep 0.01 until File.size?(written) || !waiting.alive?
        return waiting.kill.join if waiting.alive?
        raise "The program never wrote child within #{seconds} seconds" if seconds > longest
        seconds *= 2
      end
    end

    it "is nothing when something stops the thread that waits for it" do
      stop_while_running("echo $$ >child; exec sleep 120")
      expect_gone
    end
  end
end
