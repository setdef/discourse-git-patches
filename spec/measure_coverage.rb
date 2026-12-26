# frozen_string_literal: true

# Fails a run of every spec in spec/lib that leaves a line or a branch of a
# file it loads from lib uncovered. Discourse runs specs from another folder,
# so it never reads this plugin's .rspec, and never loads this.
#
# `bundle exec rake` splits those specs between processes, none of which is given
# spec/lib, so it sets MEASURE_COVERAGE. SimpleCov then adds up what each ran.
if ARGV.include?("spec/lib") || ENV.key?("MEASURE_COVERAGE")
  require "simplecov"

  SimpleCov.start do
    enable_coverage :branch
    skip "/spec/"
    # The first of several processes waits for the others, and checks nothing when
    # they take longer than this, as they may on a busy computer.
    parallel_wait_timeout 3600
    # SimpleCov otherwise sums up a run that passed on standard error, as a warning would be.
    formatter SimpleCov::Formatter::HTMLFormatter.new(silent: true)
    coverage(:line) { minimum 100, per: :file }
    coverage(:branch) { minimum 100, per: :file }
  end
end
