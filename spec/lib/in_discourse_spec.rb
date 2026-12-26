# frozen_string_literal: true

require "open3"
require "rbconfig"

# The shell script that is the container's first process until the command is, with
# every program that it runs stood in for.
RSpec.describe "bin/in-discourse, getting Discourse ready," do # rubocop:disable RSpec/DescribeClass
  script = File.expand_path("../../bin/in-discourse", __dir__)
  stand_ins = %w[git redis-server chown sudo pnpm bin/rake script/silence_successful_output]

  # bundle: what stands in for Bundler. Returns what the command printed, and the exit
  # status.
  define_method(:run_setup) do |bundle: ":"|
    setup, = Open3.capture2(RbConfig.ruby, "-e", "load ARGV[0]; print Container::SETUP", script)
    functions = stand_ins.map { |name| "#{name}() { :; }\n" }.join
    program = "#{functions}bundle() { #{bundle}; }\n#{setup}"
    options = ["-euo", "pipefail", "-c", program, "in-discourse"]
    output, _progress, status =
      Open3.capture3(
        { "PGUSER" => "a", "PGPASSWORD" => "b" },
        "bash",
        *options,
        "echo",
        "ran the command",
      )
    [output, status.exitstatus]
  end

  it "then runs the command" do
    expect(run_setup).to eq(["ran the command\n", 0])
  end

  # Bash goes on after SIGINT when the program that it waits for does, and Linux drops
  # SIGTERM for the first process of a container that has no handler for it.
  { "INT" => 130, "TERM" => 143 }.each do |signal, status|
    it "stops at SIG#{signal}, and never runs the command" do
      expect(run_setup(bundle: "sh -c 'kill -#{signal} $PPID'")).to eq(["", status])
    end
  end
end
