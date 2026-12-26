# frozen_string_literal: true

require "rbconfig"
require_relative "processor_time"

RSpec.describe ProcessorTime do
  let(:work) do
    "t = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID) + 0.2; " \
      "nil while Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID) < t"
  end

  it "has the time of this process, and of the programs that it runs" do
    expect(described_class.of { eval(work) }).to be_between(0.15, 1) # rubocop:disable Security/Eval
    expect(described_class.of { system(RbConfig.ruby, "--disable=gems", "-e", work) }).to be > 0.15
    expect(described_class.of { IO.select(nil, nil, nil, 0.1) }).to be < 0.1
  end
end
