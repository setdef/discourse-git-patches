# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The checks that run each day" do # rubocop:disable RSpec/DescribeClass
  let(:workflows) do
    RepositoryFiles
      .matching(".github/workflows/*.yml")
      .to_h { |path, text| [File.basename(path), YAML.safe_load(text)] }
  end

  let(:steps) { workflows.dig("daily.yml", "jobs", "start", "steps").to_a }
  let(:runs) { steps.filter_map { |step| step["run"] }.join }
  let(:checks) { %w[mutation.yml newest-discourse.yml newest-rdoculous.yml git-am.yml] }

  # YAML 1.1 reads the key on as true.
  def triggers(name) = workflows.fetch(name).fetch(true)

  # A schedule runs with the files of the default branch, which may be stable.
  it "have no schedule of their own" do
    scheduled = workflows.keys.select { |name| triggers(name).key?("schedule") }
    expect(scheduled).to contain_exactly("build-cop.yml", "daily.yml", "overdue.yml")
  end

  # GitHub starts some of these runs hours late, and others never.
  it "are started by a workflow that asks GitHub for 48 runs a day" do
    expect(triggers("daily.yml")).to eq(
      "schedule" => [{ "cron" => "7,37 * * * *" }],
      "workflow_dispatch" => nil,
    )
  end

  it "are started by bin/daily-checks, which GitHub can start them on trunk" do
    expect(steps.filter_map { |step| step["run"] }.first).to eq("ruby bin/daily-checks start")
    expect(checks.map { |name| triggers(name).keys }).to all(include("workflow_dispatch"))
  end

  # Two runs at once would both find that a check hasn't run today. A run by hand has a
  # group of its own, since GitHub cancels a run that waits when another comes to wait.
  it "are started by one scheduled run at a time, which holds back none by hand" do
    expect(workflows.dig("daily.yml", "concurrency")).to eq(
      "group" => "daily-checks-${{ github.event_name }}",
      "cancel-in-progress" => false,
    )
  end

  it "never have two runs of one check at once" do
    groups = checks.map { |name| workflows.dig(name, "concurrency") }
    expect(groups).to eq(
      %w[mutation newest-discourse newest-rdoculous git-am].map do |group|
        { "group" => group, "cancel-in-progress" => false }
      end,
    )
  end

  it "have an issue filed when one of them can't be started" do
    expect(runs).to include(
      'report-check passed "Daily checks"',
      'report-check failed "Daily checks"',
    )
  end

  # A run of daily.yml can't report that GitHub started none.
  it "are reported as overdue by a workflow that pushes start too" do
    expect(triggers("overdue.yml")).to include(
      "workflow_run" => {
        "workflows" => [workflows.dig("ci.yml", "name")],
        "types" => ["completed"],
      },
      "schedule" => [{ "cron" => "22 * * * *" }],
    )
    job = workflows.dig("overdue.yml", "jobs", "overdue")
    expect(job["permissions"]).to eq("contents" => "read", "actions" => "read", "issues" => "write")
    expect(job["steps"].last["run"]).to eq("ruby bin/daily-checks overdue")
    # Two runs at once would file an issue each.
    expect(workflows.dig("overdue.yml", "concurrency")).to eq(
      "group" => "overdue",
      "cancel-in-progress" => false,
    )
  end

  it "files an issue when mutation testing on trunk fails, and closes it when it passes" do
    report = workflows.dig("mutation.yml", "jobs", "report")
    expect(report.values_at("needs", "if")).to eq(
      ["mutants", "${{ !cancelled() && github.ref == 'refs/heads/trunk' }}"],
    )
    expect(report["permissions"]).to eq("contents" => "read", "issues" => "write")
    expect(report["steps"].last["run"]).to include(
      'report-check passed "Mutation testing"',
      'report-check failed "Mutation testing"',
    )
  end

  it "compares with git am apart from CI, whose failures hold back releases" do
    expect(workflows.fetch("ci.yml").to_s).not_to include("compare")
    step = workflows.dig("git-am.yml", "jobs", "compare", "steps").last
    # bash, so that the exit status is the comparison's and not tee's.
    expect(step["shell"]).to eq("bash")
    expect(step["run"]).to include("ruby bin/compare-in-discourse 2>&1 | tee", "GITHUB_OUTPUT")
  end

  it "reports what the comparison with git am on trunk says, however it ended" do
    jobs = workflows.dig("git-am.yml", "jobs")
    expect(jobs["report"].values_at("needs", "if")).to eq(
      ["compare", "${{ !cancelled() && github.ref == 'refs/heads/trunk' }}"],
    )
    writers = jobs.select { |_name, job| job["permissions"].value?("write") }
    expect(writers.keys).to eq(["report"])
    step = jobs["report"]["steps"].last
    expect(step["env"]).to include(
      "RESULT" => "${{ needs.compare.result }}",
      "VERDICT" => "${{ needs.compare.outputs.verdict }}",
    )
    expect(step["run"]).to eq('ruby bin/report-comparison "$RESULT"')
  end
end
