# frozen_string_literal: true

module GitPatches
  # The plain-text body of an email in the form `git format-patch` writes:
  # optional in-body headers, the commit message, a `---` line, a diffstat,
  # and the diff. It splits the body where `git am` splits it.
  class FormatPatchBody
    IN_BODY_HEADER = /\A(?<name>from|subject|date):[ \t]*(?<value>.*?)\s*\z/i
    CONTINUATION = /\A[ \t]+\S/
    SEPARATOR = /\A---[ \t]*\z/
    PATCH_BREAK = Regexp.union(SEPARATOR, /\Adiff -/, /\AIndex: /)
    STAT_LINE = /\A .*\| +(?:\d+ ?[+-]*|Bin\b.*)\z/
    DIFF_HEADER = /\Adiff --git /

    # The in-body headers, by capitalized name: "From", "Subject", "Date".
    attr_reader :headers

    def initialize(text)
      @lines = text.to_s.gsub(/\r\n?/, "\n").split("\n", -1)
      @headers = {}
      @message_start = read_in_body_headers
      @separator = first_line(PATCH_BREAK, from: @message_start)
    end

    # Whether the body has a `---` line, a diffstat after it, and a
    # `diff --git` line after that.
    def patch?
      return false unless @separator && @lines[@separator].match?(SEPARATOR)
      first_diff = first_line(DIFF_HEADER, from: @separator + 1)
      !first_diff.nil? &&
        @lines[(@separator + 1)...first_diff].any? { |line| line.match?(STAT_LINE) }
    end

    # The commit message below the subject, without leading or trailing blank lines.
    def message
      @lines[@message_start...(@separator || @lines.size)].join("\n").strip
    end

    # Everything after the `---` line: the diffstat, the diff, and any signature.
    def diff
      return "" unless @separator
      text = @lines[(@separator + 1)..].join("\n")
      text.end_with?("\n") ? text : "#{text}\n"
    end

    private

    def first_line(pattern, from:)
      (from...@lines.size).find { |index| @lines[index].match?(pattern) }
    end

    def read_in_body_headers
      index = skip_blank(0)
      while (header = @lines[index]&.match(IN_BODY_HEADER))
        value = header[:value]
        index += 1
        while @lines[index]&.match?(CONTINUATION)
          value = "#{value} #{@lines[index].strip}"
          index += 1
        end
        @headers[header[:name].capitalize] = value
      end
      @headers.empty? ? index : skip_blank(index)
    end

    def skip_blank(index)
      index += 1 while @lines[index]&.strip == ""
      index
    end
  end
end
