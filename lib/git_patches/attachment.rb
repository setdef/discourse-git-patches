# frozen_string_literal: true

module GitPatches
  # A file that was attached to a patch's email and isn't text, such as an image. Git
  # reads its bytes after the diff, and applies nothing of them.
  module Attachment
    # A line at which Git can start to apply something.
    START = /^(?:diff --git |--- |@@ -)/n
    HUNK = /\A@@ -/n

    # A line that is in no hunk.
    OUTSIDE = /^[^ +\-\\\n]/n
    private_constant :START, :HUNK, :OUTSIDE

    # changes: the bytes that Git reads, with line endings as Git reads them.
    # Returns them without those of an attached file, where that leaves out nothing
    # that Git can apply.
    def self.cut_from(changes)
      after = after_last_hunk(changes)
      return changes unless changes.index("\0", after)
      text = changes.byteslice(after..).each_line.take_while { |line| text?(line) }
      changes.byteslice(0, after) + text.join
    end

    # Where the changes have a line that comes after all of the diff, or their end.
    def self.after_last_hunk(changes)
      start = changes.rindex(START) || changes.bytesize
      hunk = changes.byteslice(start..).match?(HUNK)
      (changes.index(OUTSIDE, start + 1) if hunk) || changes.bytesize
    end

    def self.text?(line)
      line.dup.force_encoding(Encoding::UTF_8).valid_encoding? && !line.include?("\0")
    end
    private_class_method :after_last_hunk, :text?
  end
end
