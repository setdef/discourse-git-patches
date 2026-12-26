# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The Discourse that the project tests" do # rubocop:disable RSpec/DescribeClass
  def settings(path) = YAML.safe_load_file(File.join(RepositoryFiles::ROOT, path))

  let(:pin) { settings(".config/discourse.yml") }
  let(:discourse) { settings(".github/workflows/ci.yml").dig("jobs", "discourse") }

  it "is a full commit, and a test image by its digest" do
    expect(pin.keys).to eq(%w[commit image])
    expect(pin["commit"]).to match(/\A\h{40}\z/)
    expect(pin["image"]).to match(/\A[^@\s]+@sha256:\h{64}\z/)
  end

  it "is what CI has Discourse's workflow test in, on one release of Ubuntu" do
    expect(discourse["needs"]).to eq("pin")
    expect(discourse["with"]).to eq(
      "core_ref" => "${{ needs.pin.outputs.commit }}",
      "container" => "${{ needs.pin.outputs.image }}",
      "runs_on" => "ubuntu-24.04",
    )
  end

  it "is written down in one place" do
    copies =
      RepositoryFiles
        .matching("{README.md,bin/*,.github/workflows/*.yml}")
        .select do |_path, bytes|
          pin.values.any? { |value| bytes.include?(value.split(/[@:]/).last) }
        end
    expect(copies.keys).to eq([])
  end
end
