# frozen_string_literal: true

require_relative "checks"
require_relative "../spec/lib/repository_files"

# The checks of this repository. docs/contributors/evidence.md says what each tells
# you, and what it needs.
module ProjectChecks
  ROOT = RepositoryFiles::ROOT
  RUBY_FILE = %r{\A(?:Gemfile|Rakefile|bin/[^/]+)\z|\.(?:rb|rake|thor)\z}
  BUNDLED = %w[bundle exec].freeze
  COMPARE = [*BUNDLED, "ruby", "bin/compare-with-git-am"].freeze

  # The checks that aren't gates: those that take longer than a contributor can wait for
  # before each push, and the documentation site's build, which CI runs after it.
  LONGER = {
    "site" => %w[ruby bin/build-site],
    "commands" => %w[ruby bin/run-documented-commands],
    "compare" => [*COMPARE, "2000"],
    "compare-sent" => [*COMPARE, "--sent", "500"],
    "compare-in-discourse" => %w[ruby bin/compare-in-discourse],
    "specs-in-discourse" => %w[ruby bin/rspec-in-discourse],
    "browser" => %w[ruby bin/browse-in-discourse],
    "upgrade" => %w[ruby bin/rehearse-upgrade],
    "mutants" => %w[ruby bin/pym-in-discourse],
  }.freeze

  # Returns the quality gates.
  def self.gates
    files = ruby_files
    Checks.new(
      [gate("lint", lint(files)), gate("format", [*BUNDLED, "stree", "check", *files]), specs],
    )
  end

  # Returns every check, the gates first.
  def self.everything
    longer = LONGER.map { |name, command| Check.new(name, command, folder: ROOT) }
    Checks.new([*gates.to_a, *longer])
  end

  # Returns the paths of the repository's Ruby files.
  def self.ruby_files = RepositoryFiles.paths.grep(RUBY_FILE)

  # Given the files, RuboCop reads no other file that is in the folder. The options
  # keep it from the settings of a folder that the repository is in.
  def self.lint(files)
    options = %w[--config .rubocop.yml --ignore-parent-exclusion --force-exclusion]
    [*BUNDLED, "rubocop", *options, *files]
  end

  # Returns the gate of the specs that need no Discourse, in as many processes as there
  # are processors. --options keeps RSpec from the settings of whoever runs them, and
  # SimpleCov adds up only what this run's processes ran.
  # folder: the one whose spec/lib it runs.
  def self.specs(folder = ROOT)
    # Discourse, where CI runs the specs, runs them in a random order, and so does the
    # gate. .rspec would give the order to mutation testing too, as pym reads it. After a
    # failure, parallel_rspec then prints the command with the seed.
    grouped = %w[--group-by filesize --serialize-stdout --verbose-rerun-command]
    options = "--options .rspec --order random"
    gate(
      "specs",
      [*BUNDLED, "parallel_rspec", *grouped, "--test-options", options, "spec/lib"],
      environment: {
        "MEASURE_COVERAGE" => "1",
      },
      discard: "coverage",
      folder: folder,
    )
  end

  def self.gate(name, command, folder: ROOT, **options)
    Gate.new(name, command, folder: folder, **options)
  end
  private_class_method :lint, :gate
end
