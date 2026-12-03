# frozen_string_literal: true

require_relative "unclosed_name"

# When this fails, put a newer git first in PATH.
RSpec.describe UnclosedName do
  it "is read to its end and no further by the Git that runs here" do
    reading = described_class.read
    expect(reading.values).to eq([["(Ivo"], ["(Ivo"], ['Ivo "(Ivo"'], ["Ivo"]])
    expect(described_class.read_past?(reading)).to be(false)
  end

  it "is read past its end by a Git that reads something else each time" do
    Dir.mktmpdir do |bin|
      script = "#!/bin/sh\necho \"Author: $MALLOC_PERTURB_\"\n"
      File.write(File.join(bin, "git"), script, perm: 0o755)
      before = ENV["PATH"]
      ENV["PATH"] = "#{bin}:#{before}"
      expect(described_class.read_past?).to be(true)
    ensure
      ENV["PATH"] = before
    end
  end
end
