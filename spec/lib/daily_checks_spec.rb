# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The checks that run each day" do # rubocop:disable RSpec/DescribeClass
  workflows =
    RepositoryFiles
      .matching(".github/workflows/*.yml")
      .to_h { |path, text| [File.basename(path), YAML.safe_load(text)] }

  steps = workflows.dig("daily.yml", "jobs", "start", "steps").to_a
  runs = steps.filter_map { |step| step["run"] }.join

  # YAML 1.1 reads the key on as true.
  triggers = ->(name) { workflows.fetch(name).fetch(true) }

  # A schedule runs with the files of the default branch, which may be stable.
  it "have no schedule of their own" do
    scheduled = workflows.keys.select { |name| triggers.(name).key?("schedule") }
    expect(scheduled).to contain_exactly("build-cop.yml", "daily.yml")
  end

  it "are each started on trunk, whatever became of the ones before them" do
    started = runs.scan(/gh workflow run (\S+) --ref trunk /).flatten
    expect(started).to eq(%w[mutation.yml newest-discourse.yml])
    expect(started.map { |name| triggers.(name).keys }).to all(include("workflow_dispatch"))
    later = steps.drop_while { |step| !step["run"].to_s.include?("mutation.yml") }.drop(1)
    expect(later.map { |step| step["if"] }).to all(eq("${{ !cancelled() }}"))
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
end
