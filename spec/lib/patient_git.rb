# frozen_string_literal: true

require_relative "../../lib/git_patches/git_program"

# The plugin stops Git after 20 seconds, which a computer that is busy with other work
# can take over an email that Git reads in less than one. A spec in spec/lib that isn't
# about that limit would then fail with no fault in the code.
module PatientGit
  SECONDS = 300
end

RSpec.configure do |config|
  # Discourse runs every spec of the plugin in one process, so this names its folder.
  config.before(absolute_file_path: %r{\A#{Regexp.escape(__dir__)}/}) do |example|
    unless example.metadata[:real_git_deadline]
      # RSpec's stub_const, under its own name, since Discourse's has another.
      RSpec::Mocks::ConstantMutator.stub("GitPatches::GitProgram::SECONDS", PatientGit::SECONDS)
    end
  end
end
