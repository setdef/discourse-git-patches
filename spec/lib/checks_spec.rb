# frozen_string_literal: true

require "rbconfig"
require "stringio"
require "tmpdir"
require_relative "../../rakelib/checks"

RSpec.describe ProjectChecks::Checks do
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  def ruby(code) = [RbConfig.ruby, "--disable=gems", "-e", code]

  def check(name, code, kind: ProjectChecks::Check, **options) =
    kind.new(name, ruby(code), folder: @folder, **options)

  def gate(name, code, **options) = check(name, code, kind: ProjectChecks::Gate, **options)

  # Runs them, and returns what they printed, and what they aborted with.
  def output_of(checks, how)
    before = $stderr
    $stderr = StringIO.new
    complaint = ""
    output =
      capture do
        checks.public_send(how)
      rescue SystemExit => e
        complaint = e.message
      end
    [output, complaint]
  ensure
    $stderr = before
  end

  # What this process, and the programs that it runs, print.
  def capture
    File.open(File.join(@folder, "output"), "w+") do |file|
      before = $stdout.dup
      $stdout.reopen(file)
      yield
      $stdout.flush
      $stdout.reopen(before)
      file.rewind
      file.read
    end
  end

  # The report is the lines after the last empty one.
  def report(output) = output.split("\n\n").last.lines(chomp: true).map { |line| line.split }

  %i[one_after_another at_once].each do |how|
    describe "##{how}" do
      it "runs every check though one fails, and says which failed" do
        checks =
          described_class.new(
            [check("first", "puts 'ran first'; exit 1"), check("second", "puts 'ran second'")],
          )
        output, complaint = output_of(checks, how)
        expect(output).to include("ran first\n", "ran second\n")
        expect(report(output)).to match([["FAIL", /\d/, "s", "first"], ["ok", /\d/, "s", "second"]])
        expect(complaint).to eq("Failed: first")
      end

      it "ends without a complaint when every check passes" do
        _output, complaint = output_of(described_class.new([gate("only", "puts 'ran'")]), how)
        expect(complaint).to eq("")
      end
    end
  end

  describe "a gate" do
    def passed?(code, **options) = gate("it", code, **options).run.passed

    it "fails when its command fails, or writes on standard error, as a warning does" do
      expect(passed?("puts 'fine'")).to be(true)
      expect(passed?("exit 1")).to be(false)
      expect(passed?("warn 'careful'")).to be(false)
    end

    it "passes over the lines on standard error that are only its command's progress" do
      progress = /\Abuild: /
      expect(passed?("warn 'build: a', 'build: b'", progress: progress)).to be(true)
      expect(passed?("warn 'build: a', 'careful'", progress: progress)).to be(false)
      expect(passed?("warn 'careful: build: a'", progress: progress)).to be(false)
    end

    it "keeps what its command writes until it is asked for it, under its name" do
      outcome = nil
      written = capture { outcome = gate("it", "puts 'out'; warn \"c\\u00E9\"").run }
      expect(written).to eq("")
      expect(outcome.output.b).to start_with("== it: ".b).and include("out\n".b, "cé\n".b)
    end

    it "runs in its folder, with its environment" do
      code = "exit(Dir.pwd == File.realpath(ENV.fetch('FOLDER')))"
      expect(passed?(code, environment: { "FOLDER" => @folder })).to be(true)
    end

    it "removes what it is to discard before it runs, so that no earlier run counts" do
      Dir.mkdir(File.join(@folder, "coverage"))
      code = "exit(!Dir.exist?('coverage'))"
      expect(passed?(code, discard: "coverage")).to be(true)
    end
  end

  describe "#only" do
    let(:checks) { described_class.new([check("a", "puts 'ran a'"), check("b", "puts 'ran b'")]) }

    it "has those named, in their own order, or all of them for no name" do
      expect(checks.only(%w[b a]).names).to eq(%w[a b])
      expect(checks.only(%w[b]).names).to eq(%w[b])
      expect(checks.only([]).names).to eq(%w[a b])
    end

    it "aborts for a name that no check has, and runs none" do
      expect { checks.only(%w[a c d]) }.to raise_error(SystemExit) { |e|
        expect(e.message).to eq("There is no check named c, d")
      }.and output("There is no check named c, d\n").to_stderr
    end
  end
end
