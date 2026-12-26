# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The scheduled run in the newest Discourse" do # rubocop:disable RSpec/DescribeClass
  def workflow(name)
    YAML.safe_load_file(File.join(RepositoryFiles::ROOT, ".github/workflows", name))
  end

  let(:newest) { workflow("newest-discourse.yml") }
  let(:jobs) { newest["jobs"] }
  let(:ci) { workflow("ci.yml")["jobs"] }

  it "runs what CI runs in Discourse, so that a Discourse that passes here passes there" do
    in_discourse = ci.select { |_name, job| job.to_s.match?(/discourse-plugin|rehearse-upgrade/) }
    expect(in_discourse.keys).to eq(%w[discourse upgrade])
    called = jobs["discourse"]
    expect(called["uses"]).to eq(ci["discourse"]["uses"])
    expect(called["with"]).to eq(
      ci["discourse"]["with"].transform_values { |value| value.sub("needs.pin.", "needs.newest.") },
    )
    expect(jobs["upgrade"]["steps"].last).to eq(ci["upgrade"]["steps"].last)
  end

  it "leaves CI's runs alone when the newest Discourse is the one that CI tests in" do
    expect(jobs.values_at("discourse", "upgrade").map { |job| job["if"] }).to all(
      eq("needs.newest.outputs.commit != needs.newest.outputs.pinned"),
    )
  end

  it "changes trunk only after every test of trunk passed" do
    expect(jobs["pin"]["needs"]).to eq(%w[newest discourse upgrade])
    expect(jobs["pin"]["if"]).to eq("github.ref == 'refs/heads/trunk'")
  end

  it "gives a job that can write nothing of Discourse's to run" do
    writers = jobs.select { |_name, job| job["permissions"].value?("write") }
    expect(writers.transform_values { |job| job["permissions"] }).to eq(
      "pin" => {
        "contents" => "write",
        "actions" => "write",
      },
      "report" => {
        "contents" => "read",
        "issues" => "write",
      },
    )
    expect(newest["permissions"]).to eq({})
  end

  it "reports on every other job, whatever became of them" do
    expect(jobs["report"]["needs"]).to eq(jobs.keys - ["report"])
    expect(jobs["report"]["if"]).to eq("${{ !cancelled() }}")
  end
end
