# frozen_string_literal: true

require "json"
require "open3"
require "rbconfig"
require "time"
require "tmpdir"

RSpec.describe "bin/report-check" do # rubocop:disable RSpec/DescribeClass
  let(:script) { File.expand_path("../../bin/report-check", __dir__) }
  let(:run_url) { "https://github.com/ada/greeter/actions/runs/7" }
  let(:environment) do
    {
      "GITHUB_REPOSITORY" => "ada/greeter",
      "GITHUB_SERVER_URL" => "https://github.com",
      "GITHUB_RUN_ID" => "7",
      "GITHUB_SHA" => "0123456789abcdef0123456789abcdef01234567",
    }
  end

  # Stands in for GitHub's command. It logs what it is told to do and what it reads, and
  # answers a request for the list of issues with a file.
  let(:gh) { <<~'RUBY' }
    require "json"
    folder, *arguments = ARGV
    listing = arguments[1] == "list"
    call = { arguments: arguments, input: arguments.include?("-") ? $stdin.read : "" }
    File.write(File.join(folder, "log"), "#{JSON.generate(call)}\n", mode: "a")
    issues = File.join(folder, "issues.json")
    puts File.read(issues) if listing && File.exist?(issues)
    exit !listing || File.exist?(issues)
  RUBY

  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      File.write(File.join(folder, "gh.rb"), gh)
      example.run
    end
  end

  def report(*arguments, details: "")
    fake = [RbConfig.ruby, File.join(@folder, "gh.rb"), @folder]
    Open3.capture3(environment, RbConfig.ruby, script, *arguments, *fake, stdin_data: details)
  end

  def open_issues(*issues) = File.write(File.join(@folder, "issues.json"), JSON.generate(issues))

  def calls = File.readlines(File.join(@folder, "log")).map { |line| JSON.parse(line) }

  def written = calls.drop(1)

  def about(check, number: 4)
    { number: number, title: "Renamed", body: "<!-- scheduled check: #{check} -->\nIt failed." }
  end

  it "files an issue that says what failed, on which commit, since when, and in which run" do
    open_issues
    before = Time.now.utc
    _output, complaint, status = report("failed", "Mutation testing", details: "- Mutants: 3\n")
    expect(status.exitstatus).to eq(0), complaint
    expect(written.map { |call| call["arguments"] }).to eq(
      [
        [
          *%w[issue create --label internal --body-file - --repo ada/greeter --title],
          "Internal (ada/greeter): The scheduled check \"Mutation testing\" fails",
        ],
      ],
    )
    body = written.first["input"]
    expect(body).to start_with("<!-- scheduled check: Mutation testing -->\n")
    expect(body).to include("[Mutation testing](#{run_url})", environment["GITHUB_SHA"])
    expect(body).to include("\n- Mutants: 3\n")
    since = Time.strptime(body[/since: (.+)$/, 1], "%Y-%m-%d %H:%M %Z")
    expect(since).to be_between(before - 60, Time.now)
  end

  it "looks among all the open issues that have the label" do
    open_issues
    report("failed", "Mutation testing")
    expect(calls.first["arguments"]).to eq(
      %w[issue list --state open --label internal --limit 1000 --json number,body] +
        %w[--repo ada/greeter],
    )
  end

  it "files no other issue while the check's issue is open, whatever its title" do
    open_issues(about("Mutation testing"))
    _output, complaint, status = report("failed", "Mutation testing")
    expect([written, status.exitstatus]).to eq([[], 0])
    expect(complaint).to include("Issue 4 is open")
  end

  it "files an issue when the open ones are about something else" do
    open_issues(about("Newest Discourse"), { number: 5, body: "" })
    report("failed", "Mutation testing")
    expect(written.map { |call| call["arguments"][1] }).to eq(%w[create])
  end

  it "closes the check's issues, and no other, when the check passes" do
    open_issues(
      about("Mutation testing"),
      about("Newest Discourse", number: 5),
      about("Mutation testing", number: 6),
    )
    _output, complaint, status = report("passed", "Mutation testing")
    expect(status.exitstatus).to eq(0), complaint
    comment = "The check passed in #{run_url}"
    expect(written.map { |call| call["arguments"] }).to eq(
      %w[4 6].map { |number| [*%w[issue close --repo ada/greeter], number, "--comment", comment] },
    )
  end

  it "changes nothing when the check passes and has no issue" do
    open_issues
    _output, _complaint, status = report("passed", "Mutation testing")
    expect([written, status.exitstatus]).to eq([[], 0])
  end

  it "fails, and files nothing, when GitHub doesn't list the issues" do
    _output, complaint, status = report("failed", "Mutation testing")
    expect([written, status.exitstatus]).to eq([[], 1])
    expect(complaint).to include("GitHub didn't list the issues")
  end

  it "says how to use it for another outcome" do
    _output, complaint, status = report("canceled", "Mutation testing")
    expect([complaint, status.exitstatus]).to eq(
      ["Usage: ruby bin/report-check failed|passed CHECK [GH...]\n", 1],
    )
  end
end
