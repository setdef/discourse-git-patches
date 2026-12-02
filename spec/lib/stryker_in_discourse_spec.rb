# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe "bin/stryker-in-discourse" do # rubocop:disable RSpec/DescribeClass
  def run(*arguments)
    script = File.expand_path("../../bin/stryker-in-discourse", __dir__)
    Open3.capture3(RbConfig.ruby, script, *arguments)
  end

  it "says how to use it, and starts nothing, for --help" do
    output, complaint, status = run("--help")
    expect([complaint, status.exitstatus]).to eq(["", 0])
    expect(output).to start_with(
      "Usage: ruby bin/stryker-in-discourse [--concurrency=N] [FILE...]\n",
    )
    expect(output).to include("--concurrency=N")
  end

  it "takes from 1 to 15 runs at once, and starts nothing for another number" do
    %w[0 16].each do |number|
      output, complaint, status = run("--concurrency=#{number}", "lib/git_patches/patch.rb")
      expect([output, complaint, status.exitstatus]).to eq(
        ["", "--concurrency takes a number from 1 to 15\n", 1],
      )
    end
  end
end
