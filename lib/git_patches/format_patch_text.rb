# frozen_string_literal: true

module GitPatches
  # The plain text of an email, in which to look for what `git format-patch`
  # writes: the commit message, a `---` line, a diffstat, and the diff.
  class FormatPatchText
    SEPARATOR = /^---[ \t\r]*$/
    STAT_LINE = /^ .*\| +(?:\d+ ?[+-]*|Bin\b.*)\r?$/
    DIFF_HEADER = /^diff --git /
    private_constant :SEPARATOR, :STAT_LINE, :DIFF_HEADER

    # text: the text, in any encoding, with any line endings.
    def initialize(text)
      below = text.b.partition(SEPARATOR).last
      @notes, @diff_header, = below.partition(DIFF_HEADER)
    end

    # Whether the text has a `---` line, a diffstat after it, and a
    # `diff --git` line after that.
    def patch? = !@diff_header.empty? && @notes.match?(STAT_LINE)
  end
end
