# frozen_string_literal: true

require_relative "code_block"

module GitPatches
  # The Markdown of a forum post that shows a patch: the commit message as
  # text, a line naming the author by name only, and the diff in a code block.
  class PatchPost
    ENGLISH_BYLINE = ->(name) { "Author: #{name}" }

    # byline: a callable that turns the author's name into the line naming them.
    def initialize(patch, byline: ENGLISH_BYLINE)
      @patch = patch
      @byline = byline
    end

    def to_s
      byline = @byline.call(@patch.author.name) if @patch.author.named?
      code = CodeBlock.new(@patch.diff, language: "diff").to_s
      [@patch.commit_message, byline, code].reject { |part| part.nil? || part.empty? }.join("\n\n")
    end
  end
end
