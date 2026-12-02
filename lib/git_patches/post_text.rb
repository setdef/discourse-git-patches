# frozen_string_literal: true

require_relative "code_block"

module GitPatches
  # The Markdown of the post that a patch arrives in: the commit message, in a
  # code block, so that Discourse makes no markup, link, or mention of it. People
  # can edit it. The patch itself is saved apart from it.
  class PostText
    # What Discourse can't keep in a post's text, or a page can't show.
    CONTROL = /[\u0000-\u0008\u000B-\u001F\u007F-\u009F]/

    # lengths: the range of lengths that a post may have.
    # filler: a sentence for a post whose message is too short or too long.
    def initialize(patch, lengths:, filler:)
      @patch = patch
      @lengths = lengths
      @filler = filler
    end

    def to_s
      return message if @lengths.cover?(message.length) && message != ""
      longer = "#{message}\n#{@filler}".lstrip
      longer.length <= @lengths.end ? longer : @filler
    end

    private

    def message
      text = @patch.commit_message.gsub(CONTROL, "\uFFFD")
      text.empty? ? "" : CodeBlock.new(text, language: "text").to_s.chomp
    end
  end
end
