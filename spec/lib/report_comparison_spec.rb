# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

# In a folder whose bin/report-check talks to nobody: it prints what it was told.
RSpec.describe "bin/report-comparison" do # rubocop:disable RSpec/DescribeClass
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  before do
    FileUtils.mkdir(File.join(@folder, "bin"))
    FileUtils.cp(File.expand_path("../../bin/report-comparison", __dir__), bin("."))
    File.write(bin("report-check"), "puts ARGV.join(' | '), $stdin.read\n")
  end

  def bin(name) = File.join(@folder, "bin", name)

  # Returns what bin/report-check was told.
  def report(result, verdict)
    command = [RbConfig.ruby, bin("report-comparison"), result, "gh"]
    output, complaint, status = Open3.capture3({ "VERDICT" => verdict }, *command)
    expect([complaint, status.exitstatus]).to eq(["", 0])
    output
  end

  def checks_told(output) = output.scan(/^(?:passed|failed) \|[^\n]*/)

  it "closes both of its issues when the comparison passed" do
    output = report("success", "Verdict after 9 of 9 emails: no offered patch differs from git am.")
    expect(checks_told(output)).to eq(
      [
        "passed | Comparison with git am | gh",
        "passed | Comparison with git am could not finish | gh",
      ],
    )
  end

  it "files a disagreement with the emails, and how to compare one again" do
    verdict = "Verdict after 9 of 9 emails: 2 differ from git am: 3 7"
    output = report("failure", verdict)
    expect(checks_told(output)).to eq(["failed | Comparison with git am | gh"])
    expect(output).to include("    #{verdict}\n", "    ruby bin/compare-in-discourse 1 NUMBER\n")
  end

  it "files a disagreement that was found before something stopped the comparison" do
    output =
      report("failure", "Verdict after 3 of 9 emails: stopped by X, and 1 differs from git am: 2")
    expect(checks_told(output)).to eq(["failed | Comparison with git am | gh"])
  end

  it "files anything else apart, as it says nothing about whether they agree" do
    verdict =
      "Verdict after 3 of 9 emails: stopped by SIGINT, not by a disagreement. None differed so far."
    output = report("cancelled", verdict)
    expect(checks_told(output)).to eq(["failed | Comparison with git am could not finish | gh"])
    expect(output).to include("    #{verdict}\n")
    expect(output).not_to include("compare-in-discourse 1")
  end

  it "files apart a comparison that gave no verdict, as when its container never started" do
    output = report("failure", "")
    expect(checks_told(output)).to eq(["failed | Comparison with git am could not finish | gh"])
    expect(output).to include("It gave no verdict.")
  end
end
