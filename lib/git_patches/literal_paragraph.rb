# frozen_string_literal: true

require "cgi"

module GitPatches
  # A paragraph of Markdown that Discourse shows as exactly the text it is
  # given, line breaks included. No Markdown, HTML, BBCode, mention, hashtag,
  # emoji, onebox, or link takes effect in it.
  class LiteralParagraph
    LINE_BREAK = /\r\n?|\n/

    def initialize(text)
      @text = text
    end

    # The paragraph as one line of Markdown and a newline, with no blank line
    # in it, so that it can stand between blank lines in a post.
    def to_s = "<p>#{CGI.escapeHTML(@text).gsub(LINE_BREAK, "<br>")}</p>\n"
  end
end
