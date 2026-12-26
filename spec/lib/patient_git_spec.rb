# frozen_string_literal: true

require "tmpdir"
require_relative "patient_git"

RSpec.describe PatientGit do
  # Returns the time that a GitProgram, as the plugin makes one, gives a program to run.
  def time_given
    given = nil
    runner = Object.new
    runner.define_singleton_method(:run) do |_command, seconds:, **|
      given = seconds
      GitPatches::Unconfined::Outcome.new(status: nil, output: "", complaint: "")
    end
    Dir.mktmpdir do |folder|
      program = GitPatches::GitProgram.new(runner: runner)
      expect { program.run("x", folder: folder, input: folder) }.to raise_error(
        GitPatches::GitProgram::Failed,
      )
    end
    given
  end

  it "has Git take its time, so that a busy computer changes no spec's result" do
    expect(time_given).to be > 60
  end

  it "leaves the plugin's limit, of 20 seconds, to a spec that asks for it", :real_git_deadline do
    expect(time_given).to be_between(19, 20)
  end
end
