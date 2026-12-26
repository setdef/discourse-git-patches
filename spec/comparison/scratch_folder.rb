# frozen_string_literal: true

require "tmpdir"

# The one temporary folder of a comparison.
module ScratchFolder
  # Yields its path, and removes it. Until then, this process and each that it starts
  # make their temporary files in it, so that removing it removes what a signal left
  # them no time to remove.
  def self.open
    Dir.mktmpdir do |folder|
      before = ENV["TMPDIR"]
      ENV["TMPDIR"] = folder
      yield folder
    ensure
      ENV["TMPDIR"] = before
    end
  end
end
