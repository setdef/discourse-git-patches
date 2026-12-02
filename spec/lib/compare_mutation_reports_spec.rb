# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

RSpec.describe "bin/compare-mutation-reports" do # rubocop:disable RSpec/DescribeClass
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  def mutant(line, status, mutator: "BooleanLiteral")
    place = { line: line, column: 3 }
    {
      id: "9",
      mutatorName: mutator,
      replacement: "false",
      location: {
        start: place,
        end: place,
      },
      status: status,
    }
  end

  def report(name, files)
    folder = File.join(@folder, name)
    FileUtils.mkdir_p(folder)
    report = {
      files:
        files.transform_values { |mutants| { language: "ruby", source: "", mutants: mutants } },
    }
    File.write(File.join(folder, "stryker.config.yml.json"), JSON.generate(report))
    folder
  end

  def compare(*names)
    script = File.expand_path("../../bin/compare-mutation-reports", __dir__)
    Open3.capture3(RbConfig.ruby, script, *names.map { |name| File.join(@folder, name) })
  end

  it "says that every mutant has the same status in both" do
    report(
      "alone",
      "lib/a.rb" => [mutant(1, "Killed"), mutant(2, "Timeout")],
      "lib/b.rb" => [mutant(1, "Killed")],
    )
    report(
      "together",
      "lib/b.rb" => [mutant(1, "Killed")],
      "lib/a.rb" => [mutant(2, "Timeout"), mutant(1, "Killed")],
    )
    output, complaint, status = compare("alone", "together")
    expect([output, complaint, status.exitstatus]).to eq(
      ["3 mutants have the same status in both.\n", "", 0],
    )
  end

  it "shows each mutant whose status differs, or that one of them lacks" do
    report("alone", "lib/a.rb" => [mutant(1, "Killed"), mutant(2, "Killed"), mutant(4, "Killed")])
    report(
      "together",
      "lib/a.rb" => [mutant(1, "Killed"), mutant(2, "Survived"), mutant(3, "Killed")],
    )
    output, _complaint, status = compare("alone", "together")
    expect(output).to eq(<<~TEXT)
      stryker.config.yml.json lib/a.rb:2:3 BooleanLiteral false: Killed, then Survived
      stryker.config.yml.json lib/a.rb:3:3 BooleanLiteral false: none, then Killed
      stryker.config.yml.json lib/a.rb:4:3 BooleanLiteral false: Killed, then none
      3 of 4 mutants differ.
    TEXT
    expect(status.exitstatus).to eq(1)
  end

  it "tells apart two mutants at one place" do
    report("alone", "lib/a.rb" => [mutant(1, "Killed"), mutant(1, "Killed", mutator: "Regex")])
    report("together", "lib/a.rb" => [mutant(1, "Killed"), mutant(1, "Survived", mutator: "Regex")])
    output, _complaint, status = compare("alone", "together")
    expect([output.lines.first, status.exitstatus]).to eq(
      ["stryker.config.yml.json lib/a.rb:1:3 Regex false: Killed, then Survived\n", 1],
    )
  end

  it "fails when there is no mutant to compare" do
    report("alone", {})
    report("together", {})
    output, complaint, status = compare("alone", "together")
    expect([output, complaint, status.exitstatus]).to eq(["", "There is no mutant in either.\n", 1])
  end

  it "says how to use it when it doesn't have two folders" do
    report("alone", "lib/a.rb" => [mutant(1, "Killed")])
    _output, complaint, status = compare("alone")
    expect(complaint).to start_with("Usage: ruby bin/compare-mutation-reports FOLDER FOLDER\n")
    expect(status.exitstatus).to eq(1)
  end
end
