# frozen_string_literal: true

require "json"
require "open3"
require "rbconfig"
require "time"
require "tmpdir"

RSpec.describe "bin/daily-checks" do # rubocop:disable RSpec/DescribeClass
  let(:script) { File.expand_path("../../bin/daily-checks", __dir__) }
  let(:checks) { %w[mutation.yml newest-discourse.yml newest-rdoculous.yml git-am.yml] }

  # Stands in for GitHub's command. It logs what it is told to do, and answers from the
  # files of its folder.
  let(:gh) { <<~'RUBY' }
    require "json"
    folder, *arguments = ARGV
    File.write(File.join(folder, "log"), "#{JSON.generate(arguments)}\n", mode: "a")
    answers = JSON.parse(File.read(File.join(folder, "answers.json")))
    case arguments.take(2)
    when %w[run list]
      check = arguments[arguments.index("--workflow") + 1]
      made = answers["runs"].fetch(check)
      exit false if made == "refused"
      puts JSON.generate(Array(made).map { |time| { createdAt: time } })
    when %w[workflow run]
      exit !answers["broken"].include?(arguments[2])
    when %w[issue list]
      puts JSON.generate(answers["issues"])
    when %w[issue create]
      File.write(File.join(folder, "issue.md"), $stdin.read)
      exit !answers["broken"].include?("issues")
    end
  RUBY

  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      File.write(File.join(folder, "gh.rb"), gh)
      example.run
    end
  end

  # A time in seconds from now, as GitHub writes one.
  def from_now(seconds) = (Time.now.utc + seconds).iso8601

  # A time today, even when midnight passes before the script reads it.
  def today = from_now(60)

  def yesterday_at_its_end = "#{(Time.now.utc - 86_400).strftime("%F")}T23:59:59Z"

  # runs: when the newest run of each check was made. A check without one has no run.
  # broken: the checks that GitHub doesn't start, and "issues" for one that it doesn't
  # file.
  # issues: the open ones.
  def daily_checks(command, runs: {}, broken: [], issues: [], event: "schedule")
    answers = { runs: checks.to_h { |check| [check, runs[check]] }, broken:, issues: }
    File.write(File.join(@folder, "answers.json"), JSON.generate(answers))
    environment = {
      "GITHUB_REPOSITORY" => "ada/greeter",
      "GITHUB_EVENT_NAME" => event,
      "GITHUB_SERVER_URL" => "https://github.com",
      "GITHUB_RUN_ID" => "7",
      "GITHUB_SHA" => "0123456789abcdef0123456789abcdef01234567",
    }
    ruby = [RbConfig.ruby, "--disable=gems"]
    fake = [*ruby, File.join(@folder, "gh.rb"), @folder]
    Open3.capture3(environment, *ruby, script, command, *fake)
  end

  def calls = File.readlines(File.join(@folder, "log")).map { |line| JSON.parse(line) }

  def started = calls.select { |call| call.take(2) == %w[workflow run] }

  def started_checks = started.map { |call| call[2] }

  describe "start" do
    it "starts on trunk each check that has never run there" do
      _output, complaint, status = daily_checks("start")
      expect(status.exitstatus).to eq(0), complaint
      expect(started).to eq(
        checks.map { |check| [*%w[workflow run], check, *%w[--ref trunk --repo ada/greeter]] },
      )
    end

    it "asks for the newest run of each check on trunk, and says so" do
      _output, complaint, _status = daily_checks("start")
      expect(calls.first).to eq(
        %w[run list --repo ada/greeter --workflow mutation.yml --branch trunk] +
          %w[--limit 1 --json createdAt],
      )
      expect(complaint).to include(
        "Asking GitHub for the newest run of mutation.yml on trunk",
        "Asking GitHub to start git-am.yml on trunk",
      )
    end

    it "starts no check that has run since midnight UTC, and each that hasn't" do
      runs = { "mutation.yml" => today, "git-am.yml" => yesterday_at_its_end }
      daily_checks("start", runs: runs)
      expect(started_checks).to eq(%w[newest-discourse.yml newest-rdoculous.yml git-am.yml])
    end

    it "starts every check in a run that was started by hand" do
      daily_checks("start", runs: checks.to_h { |c| [c, today] }, event: "workflow_dispatch")
      expect(started_checks).to eq(checks)
    end

    it "starts the others, and fails, when GitHub doesn't start one" do
      _output, _complaint, status = daily_checks("start", broken: ["mutation.yml"])
      expect([started_checks, status.exitstatus]).to eq([checks, 1])
    end

    it "leaves a check alone, and fails, when GitHub doesn't list its runs" do
      _output, complaint, status = daily_checks("start", runs: { "mutation.yml" => "refused" })
      expect([started_checks, status.exitstatus]).to eq([checks.drop(1), 1])
      expect(complaint).to include("GitHub didn't list the runs of mutation.yml")
    end
  end

  describe "overdue" do
    let(:title) { 'Internal (ada/greeter): The scheduled check "Daily checks on time" fails' }
    let(:open_issue) { { number: 4, body: "<!-- scheduled check: Daily checks on time -->\n" } }

    def days_ago(days) = from_now(-days * 86_400)

    def all_at(time) = checks.to_h { |check| [check, time] }

    def filed = File.read(File.join(@folder, "issue.md"))

    def issue_calls = calls.select { |call| call.first == "issue" }.map { |call| call.take(2) }

    it "files an issue that says which checks haven't run for two days, and since when" do
      late = days_ago(2.01)
      runs = {
        "mutation.yml" => late,
        "newest-discourse.yml" => days_ago(1.99),
        "newest-rdoculous.yml" => days_ago(1.99),
      }
      _output, complaint, status = daily_checks("overdue", runs: runs)
      expect(status.exitstatus).to eq(0), complaint
      expect(calls.last).to include("create", title)
      last = Time.iso8601(late).strftime("%Y-%m-%d %H:%M UTC")
      expect(filed).to include(
        "\n- mutation.yml last ran on trunk at #{last}\n- git-am.yml has never run on trunk\n",
      )
      expect(filed).not_to include("newest-discourse.yml")
    end

    it "closes the issue once each check has run within two days" do
      daily_checks("overdue", runs: all_at(days_ago(1.99)), issues: [open_issue])
      expect(issue_calls).to eq([%w[issue list], %w[issue close]])
    end

    it "starts no check" do
      daily_checks("overdue")
      expect(started).to eq([])
    end

    it "fails when GitHub doesn't file the issue" do
      _output, _complaint, status = daily_checks("overdue", broken: ["issues"])
      expect(status.exitstatus).to eq(1)
    end

    it "fails, and changes no issue, when GitHub doesn't list a check's runs" do
      runs = all_at(days_ago(3)).merge("git-am.yml" => "refused")
      _output, complaint, status = daily_checks("overdue", runs: runs, issues: [open_issue])
      expect([issue_calls, status.exitstatus]).to eq([[], 1])
      expect(complaint).to include("GitHub didn't list the runs of git-am.yml")
    end
  end

  it "says how to use it for another command" do
    _output, complaint, status = daily_checks("stop")
    expect([complaint, status.exitstatus]).to eq(
      ["Usage: ruby bin/daily-checks start|overdue [GH...]\n", 1],
    )
  end
end
