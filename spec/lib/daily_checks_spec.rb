# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The checks that run each day" do # rubocop:disable RSpec/DescribeClass
  workflows =
    RepositoryFiles
      .matching(".github/workflows/*.yml")
      .to_h { |path, text| [File.basename(path), YAML.safe_load(text)] }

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
