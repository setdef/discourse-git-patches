# frozen_string_literal: true

require "tmpdir"
require_relative "../../../lib/git_patches/unconfined"

RSpec.describe GitPatches::Unconfined do
  # The most processes that the program may start.
  def limit(platform)
    Dir.mktmpdir do |folder|
      described_class
        .new(platform: platform)
        .run(
          # Dash names the limit -p, and Bash names it -u. Ruby would start a thread, which
          # Linux counts as a process.
          ["/bin/sh", "-c", "ulimit -u 2>/dev/null || ulimit -p"],
          environment: {
          },
          folder: folder,
          input: File::NULL,
          seconds: 20,
          bytes: 1_000_000,
        )
        .output
    end
  end

  it "lets the program start no other on Linux, and lets it elsewhere" do
    expect(limit("x86_64-linux")).to eq("0\n")
    expect(limit("arm64-darwin25")).not_to eq("0\n")
  end
end
