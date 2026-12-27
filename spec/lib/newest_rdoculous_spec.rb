# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The scheduled build with the newest RDoculous" do # rubocop:disable RSpec/DescribeClass
  def workflow(name)
    YAML.safe_load_file(File.join(RepositoryFiles::ROOT, ".github/workflows", name))
  end

  let(:newest) { workflow("newest-rdoculous.yml") }
  let(:jobs) { newest["jobs"] }

  def script(job) = jobs.dig(job, "steps").filter_map { it["run"] }.join

  it "builds the site as CI does, with the newest release, from trunk and every tag" do
    build = jobs.dig("newest", "steps").last
    expect(workflow("ci.yml").dig("jobs", "site", "steps").last["run"]).to eq("ruby bin/build-site")
    expect(build["run"]).to eq('ruby bin/build-site --rdoculous="$RELEASE"')
    expect(build["env"]).to eq("RELEASE" => "${{ steps.newest.outputs.release }}")
    expect(jobs.dig("newest", "steps").first["with"]).to include("fetch-depth" => 0)
  end

  it "builds and changes nothing when the newest release is the one in the Dockerfile" do
    expect(jobs.dig("newest", "steps").last["if"]).to eq(
      "steps.newest.outputs.release != steps.newest.outputs.pinned",
    )
    expect(jobs.dig("pin", "if")).to include(
      "needs.newest.outputs.release != needs.newest.outputs.pinned",
    )
  end

  # Without a status function in its condition, a job runs only when those that it
  # needs passed.
  it "changes trunk only after the site was as it should be" do
    expect(jobs.dig("pin", "needs")).to eq("newest")
    expect(jobs.dig("pin", "if")).to start_with("github.ref == 'refs/heads/trunk' && ")
    expect(jobs.dig("pin", "if")).not_to match(/always|cancelled|failure/)
    expect(script("pin")).to include(".config/rdoculous/Dockerfile", "gh workflow run ci.yml ")
  end

  it "gives a job that can write nothing of RDoculous's to run" do
    writers = jobs.select { |_name, job| job["permissions"].value?("write") }
    expect(writers.keys).to eq(%w[pin report])
    expect(writers.keys.map { script(it) }.join).not_to match(
      %r{^ *ruby bin/build-site|docker|podman},
    )
    expect(newest["permissions"]).to eq({})
  end

  it "reports on every other job, whatever became of them, with the command to run" do
    expect(jobs["report"]["needs"]).to eq(jobs.keys - ["report"])
    expect(jobs["report"]["if"]).to eq("${{ !cancelled() }}")
    expect(script("report")).to include(
      'report-check passed "Newest RDoculous"',
      'report-check failed "Newest RDoculous"',
      "ruby bin/build-site --rdoculous=$RELEASE",
    )
  end
end
