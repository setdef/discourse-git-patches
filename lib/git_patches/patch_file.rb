# frozen_string_literal: true

require_relative "encoded_words"

module GitPatches
  # A patch as a `git format-patch` file for `git am`: `From:`, `Date:`, and
  # `Subject:` headers, the author's `From:` line again and the message, and the
  # changes, from the `---` line on. It has no other header of the email the patch
  # came in.
  #
  # `git am` makes one commit of it, the one the patch describes, whatever the
  # text of the patch. Text that git would read as a header is written so that
  # git reads it as text. The file starts with `From:`, not with the `From ` line
  # of an mbox, so git reads all of it as one email.
  class PatchFile
    def initialize(patch)
      @patch = patch
    end

    # Returns the bytes of the file.
    def to_s = "#{headers}\n".b + message.b + @patch.changes

    private

    def headers
      values = { "From" => @patch.author.to_s, "Date" => @patch.date, "Subject" => @patch.subject }
      values.filter_map { |name, value| header(name, value) }.join
    end

    def header(name, value)
      "#{name}: #{EncodedWords.protect(value)}\n" unless value.empty?
    end

    # Git reads headers in the body up to a blank line, so after this one it
    # reads no line of the message as a header.
    def message
      return "" if @patch.message.empty?
      "#{header("From", @patch.author.to_s)}\n#{@patch.message}"
    end
  end
end
