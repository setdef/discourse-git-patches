# frozen_string_literal: true

require "rbconfig"
require "tmpdir"
require_relative "../comparison/scratch_folder"

RSpec.describe ScratchFolder do
  it "has the folder of each temporary file of this process, and of what it starts, in it" do
    before = ENV["TMPDIR"]
    outer = nil
    described_class.open do |folder|
      outer = folder
      # Nothing removes this one, as when a signal cuts its removal short.
      expect(File.dirname(Dir.mktmpdir)).to eq(folder)
      started = IO.popen([RbConfig.ruby, "-rtmpdir", "-e", "print Dir.tmpdir"], &:read)
      expect(started).to eq(folder)
    end
    expect(Dir.exist?(outer)).to be(false)
    expect(ENV["TMPDIR"]).to eq(before)
  end
end
