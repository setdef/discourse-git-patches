# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe "bin/check-everything" do # rubocop:disable RSpec/DescribeClass
  script = File.expand_path("../../bin/check-everything", __dir__)

  %w[-h --help].each do |flag|
    it "says how to use it, and runs no check, for #{flag}" do
      output, _complaint, status = Open3.capture3(RbConfig.ruby, script, flag)
      expect(status.exitstatus).to eq(0)
      expect(output).to start_with("Usage: ruby bin/check-everything [CHECK...]\n")
      expect(output).to include("lint", "mutants")
      expect(output).not_to include("==")
    end
  end

  it "refuses a check that it doesn't have" do
    _output, complaint, status = Open3.capture3(RbConfig.ruby, script, "lint", "--lint")
    expect(complaint).to end_with("There is no check named --lint\n")
    expect(status.exitstatus).to eq(1)
  end
end
