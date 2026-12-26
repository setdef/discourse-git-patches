# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "shellwords"
require "tmpdir"
require_relative "../../rakelib/project_checks"

RSpec.describe "bundle exec rake" do # rubocop:disable RSpec/DescribeClass
  def rake(*arguments)
    environment = { "RAKE_COLUMNS" => "80" }
    Open3.capture3(environment, RbConfig.ruby, "-S", "rake", *arguments, chdir: ProjectChecks::ROOT)
  end

  it "lists two commands, each with the whole sentence that says when to run it" do
    output, _complaint, status = rake("-T")
    expect(status.exitstatus).to eq(0)
    expect(output.lines(chomp: true)).to eq(
      [
        "rake default            # Run before each push; leaves out mutation testing",
        "rake everything[check]  # Run to check everything, which takes hours",
      ],
    )
  end

  it "refuses to run a check that there isn't" do
    _output, complaint, status = rake("everything[lint,--lint]")
    expect(complaint).to include("There is no check named --lint\n")
    expect(status.exitstatus).to eq(1)
  end

  it "runs as quality gates the checks that need no Discourse and take seconds" do
    expect(ProjectChecks.gates.names).to eq(%w[lint format specs])
  end

  # Its twenty examples fail, so that the check says how to run them again, and it
  # prints the order in which they ran.
  def failing_specs(folder)
    FileUtils.mkdir_p(File.join(folder, "spec/lib"))
    File.write(File.join(folder, ".rspec"), "")
    File.write(File.join(folder, "spec/lib/order_spec.rb"), <<~RUBY)
      RSpec.describe "examples" do
        ran = []
        20.times { |number| it(number.to_s) { ran << number and raise } }
        after(:context) { puts "ran \#{ran.join(",")}" }
      end
    RUBY
  end

  # Runs a line as a shell would, with the variables that it starts with.
  def run_again(line, folder)
    words = Shellwords.split(line)
    variables = words.take_while { |word| word.include?("=") }
    environment = variables.to_h { |word| word.split("=", 2) }
    Open3.capture2e(environment, *words.drop(variables.size), chdir: folder).first
  end

  it "runs the specs in a random order, and says how to run them in that order again" do
    Dir.mktmpdir do |folder|
      failing_specs(folder)
      output = ProjectChecks.specs(folder).run.output
      order = output[/ran [\d,]+/]
      expect(order.to_s.scan(/\d+/).size).to eq(20)
      expect(order).not_to eq("ran #{(0..19).to_a.join(",")}")
      command = output[/run the group again:\R\R(.+?)\R/, 1]
      expect(command).to include("--seed")
      expect(run_again(command, folder)[/ran [\d,]+/]).to eq(order)
    end
  end

  it "runs every check of the project in the complete command, the gates first" do
    expect(ProjectChecks.everything.names).to eq(
      %w[
        lint
        format
        specs
        site
        commands
        compare
        compare-sent
        compare-in-discourse
        specs-in-discourse
        browser
        upgrade
        mutants
      ],
    )
  end

  it "compares in Discourse as the daily check does" do
    command = ProjectChecks::LONGER.fetch("compare-in-discourse")
    expect(command).to eq(%w[ruby bin/compare-in-discourse])
  end

  it "has RuboCop and Syntax Tree read the Ruby files that Git tracks" do
    files = ProjectChecks.ruby_files
    expect(files).to include("Gemfile", "Rakefile", "plugin.rb", "bin/build-site")
    expect(files).to include("lib/tasks/git_patches.rake", "rakelib/checks.rb")
    expect(files.grep(/\.(?:md|yml)\z/)).to eq([])
  end
end
