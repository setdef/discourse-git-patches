# frozen_string_literal: true

require_relative "rakelib/project_checks"

desc <<~TEXT
  Run before each push; leaves out mutation testing.
  Runs the quality gates, at once. The complete command is everything.
TEXT
task(:default) { ProjectChecks.gates.at_once }

desc <<~TEXT
  Run to check everything, which takes hours.
  Runs every check, mutation testing too, one after another. Name checks to run only
  those, as in: bundle exec rake "everything[lint,specs]"
TEXT
task(:everything, [:check]) do |_task, arguments|
  ProjectChecks.everything.only(arguments.to_a).one_after_another
end
