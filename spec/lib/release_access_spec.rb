# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The GitHub App that releases" do # rubocop:disable RSpec/DescribeClass
  let(:workflows) do
    RepositoryFiles
      .matching(".github/workflows/*.yml")
      .to_h { |path, text| [File.basename(path), YAML.safe_load(text)] }
  end
  let(:release) { workflows.dig("ci.yml", "jobs", "release") }

  it "tags and moves stable where the run's token can't" do
    expect(release["with"]).to eq(
      "app-id" => "${{ vars.RELEASE_APP_ID }}",
      "app-environment" => "release",
    )
    expect(release["secrets"]).to eq("app-private-key" => "${{ secrets.RELEASE_APP_PRIVATE_KEY }}")
  end

  it "has a key that the release job alone can read" do
    readers =
      workflows.flat_map do |name, workflow|
        workflow["jobs"].filter_map do |id, job|
          environments = [job["environment"], job.dig("with", "app-environment")]
          names = environments.map { |value| value.is_a?(Hash) ? value["name"] : value }
          reads = names.include?("release") || job.to_s.include?("RELEASE_APP_PRIVATE_KEY")
          "#{name} #{id}" if reads || job["secrets"] == "inherit"
        end
      end
    expect(readers).to eq(["ci.yml release"])
  end
end
