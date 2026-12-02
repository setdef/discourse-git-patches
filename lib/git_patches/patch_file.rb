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
    QUOTED_PRINTABLE = <<~HEADERS
      MIME-Version: 1.0
      Content-Type: text/plain; charset=UTF-8
      Content-Transfer-Encoding: quoted-printable
    HEADERS

    # Quoted-printable with no line of the patch broken into several, which Git takes
    # long to put together again when there are thousands.
    UNBROKEN = "M1000000000"
    private_constant :QUOTED_PRINTABLE, :UNBROKEN

    def initialize(patch)
      @patch = patch
    end

    # Returns the bytes of the file, which are all ASCII when a part of it has to be
    # encoded.
    def to_s
      body = message.b + @patch.changes
      return "#{headers(ascii: false)}\n".b + body unless encoded?(body)
      "#{headers(ascii: true)}#{QUOTED_PRINTABLE}\n" + [body].pack(UNBROKEN)
    end

    private

    # Git drops a carriage return before a line feed, and anything on the way to it
    # can take bytes that aren't text for something else.
    def encoded?(body)
      text = body.dup.force_encoding(Encoding::UTF_8)
      !text.valid_encoding? || text.match?(/[\r\0]/)
    end

    def headers(ascii:)
      values = { "From" => @patch.author.to_s, "Date" => @patch.date, "Subject" => @patch.subject }
      values.filter_map { |name, value| header(name, value, ascii: ascii) }.join
    end

    def header(name, value, ascii:)
      "#{name}: #{EncodedWords.protect(value, ascii: ascii)}\n" unless value.empty?
    end

    # Git reads headers in the body up to a blank line, so after this one it
    # reads no line of the message as a header.
    def message
      return "" if @patch.message.empty?
      "#{header("From", @patch.author.to_s, ascii: false)}\n#{@patch.message}"
    end
  end
end
