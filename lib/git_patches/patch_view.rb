# frozen_string_literal: true

require "cgi"

module GitPatches
  # The HTML that shows a patch under its post: a line naming the author by name
  # only, and the diff, or the diffstat when the diff is too long to show.
  class PatchView
    # The most characters of a diff that a page shows.
    LIMIT = 150_000

    CONTROL = /[\u0000-\u0008\u000B-\u001F\u007F-\u009F]/

    # byline: a callable that turns the author's name into the line naming them.
    # notice: what a page says in place of a diff that is too long.
    def initialize(patch, byline:, notice:)
      @patch = patch
      @byline = byline
      @notice = notice
    end

    def to_html = [author, *diff].compact.join("\n")

    private

    def author
      paragraph(@byline.call(@patch.author.name)) if @patch.author.named?
    end

    def diff
      text = visible(@patch.shown_diff)
      return [code("diff", text)] if text.length <= LIMIT
      [
        (code("plaintext", "#{diffstat}\n") if diffstat.length.between?(1, LIMIT)),
        paragraph(@notice),
      ]
    end

    def diffstat = visible(@patch.diffstat)

    # The text with a symbol in place of each control character but tabs and line
    # feeds, as ␛ for an escape.
    def visible(text)
      text.gsub(CONTROL) do |character|
        code = character.ord
        next format("<U+%04X>", code) if code > 0x7F
        (code == 0x7F ? 0x2421 : 0x2400 + code).chr(Encoding::UTF_8)
      end
    end

    def code(language, text)
      %(<pre data-code-wrap="#{language}"><code class="lang-#{language}">#{CGI.escapeHTML(text)}</code></pre>)
    end

    def paragraph(text) = "<p>#{CGI.escapeHTML(text)}</p>"
  end
end
