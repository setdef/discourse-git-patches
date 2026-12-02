# frozen_string_literal: true

require "timeout"
require "tmpdir"
require_relative "../../../lib/git_patches/child_process"

RSpec.describe GitPatches::ChildProcess do
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  def gone?(pid)
    Process.kill(0, pid)
    false
  rescue Errno::ESRCH
    true
  end

  def open_files = ObjectSpace.each_object(IO).count { |io| !io.closed? }

  it "leaves no file open, whether the command starts or not" do
    before = open_files
    described_class.run("true", seconds: 30)
    expect(open_files).to eq(before)
    expect { described_class.run(File.join(@folder, "none"), seconds: 30) }.to raise_error(
      Errno::ENOENT,
    )
    expect(open_files).to eq(before)
  end

  it "leaves nothing running when something stops the thread between starting it and waiting" do
    pid_file = File.join(@folder, "pid")
    allow(Process).to receive(:spawn).and_wrap_original do |spawn, *arguments, **options|
      spawn
        .call(*arguments, **options)
        .tap do |pid|
          File.write(pid_file, pid.to_s)
          Thread.current.raise(Interrupt)
        end
    end
    stopped =
      Thread.new do
        Thread.current.report_on_exception = false
        described_class.run("sleep", "60", seconds: 30)
      end
    Timeout.timeout(5) { Thread.pass until File.size?(pid_file) }
    pid = Integer(File.read(pid_file))
    expect { Timeout.timeout(5) { stopped.join } }.to raise_error(Interrupt)
    Timeout.timeout(5) { Thread.pass until gone?(pid) }
  ensure
    Process.kill(:KILL, pid) if pid && !gone?(pid)
  end
end
