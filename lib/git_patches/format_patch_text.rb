# frozen_string_literal: true

module GitPatches
  # The plain text of an email, in which to look for what `git format-patch`
  # writes: the commit message, a `---` line, a diffstat, and the diff.
  class FormatPatchText
    SEPARATOR = /^---[ \t\r]*$/
    STAT_LINE = /^ .*\| +(?:\d+ ?[+-]*|Bin\b.*)\r?$/
    DIFF_HEADER = /^diff --git /
    BLANK_LINE = /\n[ \t]*\n/
    private_constant :SEPARATOR, :STAT_LINE, :DIFF_HEADER, :BLANK_LINE

    # text: the text, in any encoding, with any line endings.
    def initialize(text)
      @above, _separator, below = text.b.partition(SEPARATOR)
      @notes, @diff_header, = below.partition(DIFF_HEADER)
    end

    # Whether the text has a `---` line, a diffstat after it, and a
    # `diff --git` line after that.
    def patch? = !@diff_header.empty? && @notes.match?(STAT_LINE)

    # What is above the `---` line, in UTF-8, for people to read when Git can't
    # read the email. An address in a `From:` line at its top is left out.
    def message
      text = @above.dup.force_encoding(Encoding::UTF_8).scrub.gsub("\r\n", "\n").strip
      text.match?(/\AFrom:/i) ? text.partition(BLANK_LINE).last : text
    end
  end
end
