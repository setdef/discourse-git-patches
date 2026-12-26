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
  IN_DISCOURSE = "plugins/discourse-git-patches/bin/compare-with-git-am"

  # What RDoculous says as it goes.
  SITE_PROGRESS = /\Ardoculous: (?:building|wrote the site to) /

  # The checks that take longer than a contributor can wait for before each push.
  LONGER = {
    "commands" => %w[ruby bin/run-documented-commands],
    "compare" => [*COMPARE, "2000"],
    "compare-sent" => [*COMPARE, "--sent", "500"],
    "compare-in-discourse" => ["ruby", "bin/in-discourse", *BUNDLED, "ruby", IN_DISCOURSE, "12000"],
    "specs-in-discourse" => %w[ruby bin/rspec-in-discourse],
    "browser" => %w[ruby bin/browse-in-discourse],
    "upgrade" => %w[ruby bin/rehearse-upgrade],
    "mutants" => %w[ruby bin/pym-in-discourse],
  }.freeze

  # Returns the quality gates.
  def self.gates
    files = ruby_files
    Checks.new(
      [
        gate("lint", lint(files)),
        gate("format", [*BUNDLED, "stree", "check", *files]),
        site,
        specs,
      ],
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

  # The documentation site. mise, which runs RDoculous, would draw its progress on
  # standard error when it first downloads it.
  def self.site
    quiet = { "MISE_QUIET" => "1" }
    gate("site", %w[ruby bin/build-site], progress: SITE_PROGRESS, environment: quiet)
  end

  # The specs that need no Discourse, in as many processes as there are processors.
  # --options keeps RSpec from the settings of whoever runs them, and SimpleCov adds
  # up only what this run's processes ran.
  def self.specs
    grouped = %w[--group-by filesize --serialize-stdout --test-options] << "--options .rspec"
    gate(
      "specs",
      [*BUNDLED, "parallel_rspec", *grouped, "spec/lib"],
      environment: {
        "MEASURE_COVERAGE" => "1",
      },
      discard: "coverage",
    )
  end

  def self.gate(name, command, **options) = Gate.new(name, command, folder: ROOT, **options)
  private_class_method :lint, :site, :specs, :gate
end
