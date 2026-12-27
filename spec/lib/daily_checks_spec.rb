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

  # YAML 1.1 reads the key on as true.
  def triggers(name) = workflows.fetch(name).fetch(true)

  # A schedule runs with the files of the default branch, which may be stable.
  it "have no schedule of their own" do
    scheduled = workflows.keys.select { |name| triggers(name).key?("schedule") }
    expect(scheduled).to contain_exactly("build-cop.yml", "daily.yml")
  end

  it "are each started on trunk, whatever became of the ones before them" do
    started = runs.scan(/gh workflow run (\S+) --ref trunk /).flatten
    expect(started).to eq(%w[mutation.yml newest-discourse.yml git-am.yml])
    expect(started.map { |name| triggers(name).keys }).to all(include("workflow_dispatch"))
    later = steps.drop_while { |step| !step["run"].to_s.include?("mutation.yml") }.drop(1)
    expect(later.map { |step| step["if"] }).to all(eq("${{ !cancelled() }}"))
  end

  it "never have two runs of one check at once" do
    groups =
      %w[mutation.yml newest-discourse.yml git-am.yml].map do |name|
        workflows.dig(name, "concurrency")
      end
    expect(groups).to eq(
      %w[mutation newest-discourse git-am].map do |group|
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
