# frozen_string_literal: true

# Fails a run of every spec in spec/lib that leaves a line or a branch of a
# file it loads from lib uncovered. Discourse runs specs from another folder,
# so it never reads this plugin's .rspec, and never loads this.
if ARGV.include?("spec/lib")
  require "simplecov"

  SimpleCov.start do
    enable_coverage :branch
    skip "/spec/"
    coverage(:line) { minimum 100, per: :file }
    coverage(:branch) { minimum 100, per: :file }
  end
end
