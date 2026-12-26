# frozen_string_literal: true

require "yaml"
require_relative "repository_files"

RSpec.describe "The Discourse that the project tests" do # rubocop:disable RSpec/DescribeClass
  root = RepositoryFiles::ROOT
  pin = YAML.safe_load_file(File.join(root, ".config/discourse.yml"))

  it "is a full commit, and a test image by its digest" do
    expect(pin.keys).to eq(%w[commit image])
    expect(pin["commit"]).to match(/\A\h{40}\z/)
    expect(pin["image"]).to match(/\A[^@\s]+@sha256:\h{64}\z/)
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
