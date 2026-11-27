# frozen_string_literal: true

module GitPatches
  # A fenced Markdown code block that no line of its content can close: its
  # fence of backticks is longer than the longest run of backticks inside.
  class CodeBlock
    BACKTICK = "`"

    def initialize(content, language: "")
      @content = content.end_with?("\n") ? content : "#{content}\n"
      @language = language
    end

    def fence
      longest = @content.scan(/#{BACKTICK}+/o).map(&:length).max || 0
      BACKTICK * [3, longest + 1].max
    end

    def to_s = "#{fence}#{@language}\n#{@content}#{fence}\n"
  end
end
