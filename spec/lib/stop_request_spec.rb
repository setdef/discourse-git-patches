# frozen_string_literal: true

require "open3"
require "rbconfig"

# In processes of their own, which the signals can't take RSpec with.
RSpec.describe "StopRequest.watch" do # rubocop:disable RSpec/DescribeClass
  def run(code)
    stop_request = File.expand_path("../comparison/stop_request", __dir__)
    command = [RbConfig.ruby, "--disable=gems", "-r", stop_request, "-e", "$stdout.sync = true"]
    Open3.capture3(*command, "-e", code)
  end

  let(:stopped) { <<~RUBY }
    StopRequest.watch do |stop|
      Process.kill(:INT, Process.pid)
      sleep(0.01) until stop.signal
      puts "finished what it was at, then saw \#{stop.signal}"
    end
    puts "not reached"
  RUBY

  # The comparison is the first process of its container, where Linux drops a signal that
  # the process sends itself and has no handler for. So it exits, as a shell would say that
  # the signal ended it.
  it "lets the block end what it is doing, and then exits as the signal's number says" do
    output, complaint, status = run(stopped)
    expect(output).to eq("finished what it was at, then saw SIGINT\n")
    expect(complaint).to eq("")
    expect(status.exitstatus).to eq(128 + Signal.list.fetch("INT"))
  end

  it "exits at a second signal, for a block that doesn't end" do
    output, _complaint, status = run(<<~RUBY)
      StopRequest.watch do |stop|
        Process.kill(:TERM, Process.pid)
        sleep(0.01) until stop.signal
        Process.kill(:TERM, Process.pid)
        sleep 60
      end
    RUBY
    expect(output).to eq("")
    expect(status.exitstatus).to eq(128 + Signal.list.fetch("TERM"))
  end

  it "returns what the block returns, when nothing asked it to stop" do
    output, = run("puts StopRequest.watch { |stop| stop.signal.inspect }")
    expect(output).to eq("nil\n")
  end
end
