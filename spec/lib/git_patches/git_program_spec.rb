# frozen_string_literal: true

require_relative "../../../lib/git_patches/git_program"
require_relative "../git_program_examples"

RSpec.describe GitPatches::GitProgram do
  it_behaves_like "a runner of Git's programs" do
    let(:runner) { GitPatches::Unconfined.new }
  end

  context "when a program can start another" do
    it_behaves_like "a runner of Git's programs" do
      let(:runner) { GitPatches::Unconfined.new(platform: "arm64-darwin") }
    end
  end
end
