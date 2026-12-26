# frozen_string_literal: true

require "fileutils"
require "json"
require "tmpdir"
require_relative "git_clone"

RSpec.describe GitClone do
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  let(:clone) do
    Dir.mkdir(File.join(@folder, "clone"))
    described_class.new(File.join(@folder, "clone"))
  end

  let(:email) { <<~EMAIL }
    From: Ada Example <ada@example.com>
    Date: Tue, 3 Nov 2026 10:00:00 +0000
    Subject: [PATCH] Add two

    ---
    diff --git a/two b/two
    new file mode 100644
    --- /dev/null
    +++ b/two
    @@ -0,0 +1 @@
    +two
  EMAIL

  # The arguments of the programs that Git starts while the block runs.
  def started_by_git
    trace = File.join(@folder, "trace")
    before = ENV["GIT_TRACE2_EVENT"]
    ENV["GIT_TRACE2_EVENT"] = trace
    yield
    File
      .foreach(trace)
      .filter_map { |line| JSON.parse(line)["argv"] if line.include?('"child_start"') }
  ensure
    ENV["GIT_TRACE2_EVENT"] = before
  end

  it "has git am start no maintenance, which would run on after it and outlive the comparison" do
    clone
    commit = nil
    started = started_by_git { commit = clone.commit_of(email) }
    expect(commit).to start_with("Ada Example <ada@example.com>")
    expect(started.flatten).not_to include("maintenance", "gc")
  end

  # nil from commit_of means that git am refused the email, which a comparison counts.
  it "raises when the repository can't be reset, rather than say that git am failed" do
    FileUtils.rm_rf(File.join(clone.folder, ".git"))
    expect { clone.commit_of(email) }.to raise_error(GitClone::Failed, /git reset/)
  end

  # As when a small computer runs out of memory.
  it "raises when something kills git" do
    killed = instance_double(Process::Status, signaled?: true, success?: false, to_s: "killed")
    capture = ->(*command, **options) do
      command.include?("am") ? ["", killed] : Open3.capture2e(*command, **options)
    end
    Dir.mkdir(File.join(@folder, "killed"))
    clone = described_class.new(File.join(@folder, "killed"), capture: capture)
    expect { clone.commit_of(email) }.to raise_error(GitClone::Failed, "git am: killed")
  end
end
