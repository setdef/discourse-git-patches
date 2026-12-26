# frozen_string_literal: true

require_relative "../../lib/git_patches/git_program"

# The plugin stops Git after 20 seconds, which a computer that is busy with other work
# can take over an email that Git reads in less than one. A spec that isn't about that
# limit would then fail with no fault in the code.
module PatientGit
  SECONDS = 300
end

RSpec.configure do |config|
  config.before do |example|
    unless example.metadata[:real_git_deadline]
      stub_const("GitPatches::GitProgram::SECONDS", PatientGit::SECONDS)
    end
  end
end
