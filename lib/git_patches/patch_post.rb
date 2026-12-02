# frozen_string_literal: true

require_relative "code_block"
require_relative "literal_paragraph"

module GitPatches
  # The Markdown of a forum post that shows a patch: the commit message in a
  # plain-text code block, a line naming the author by name only, and the diff
  # in a diff code block. Discourse shows the message and the author's name as
  # they are in the patch, character for character: no Markdown, HTML, BBCode,
  # mention, hashtag, emoji, onebox, or link takes effect in either.
  class PatchPost
    ENGLISH_BYLINE = ->(name) { "Author: #{name}" }

    # byline: a callable that turns the author's name into the line naming
    # them, as plain text.
    def initialize(patch, byline: ENGLISH_BYLINE)
      @patch = patch
      @byline = byline
    end

    def to_s = [message, byline, diff].compact.join("\n")

    private

    def message
      text = @patch.commit_message
      CodeBlock.new(text, language: "text").to_s unless text.empty?
    end

    def byline
      LiteralParagraph.new(@byline.call(@patch.author.name)).to_s if @patch.author.named?
    end

    def diff = CodeBlock.new(@patch.shown_diff, language: "diff").to_s
  end
end
