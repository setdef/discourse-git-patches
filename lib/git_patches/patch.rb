# frozen_string_literal: true

require_relative "attachment"
require_relative "author"

module GitPatches
  # One commit, as the email that it came in carries it.
  #
  # subject: the subject as it was sent.
  # summary: the subject as Git records it, without `Re:` and `[PATCH 2/3]`.
  # message: the rest of the commit message.
  # changes: the bytes that Git applies: the `---` line, any notes, the diffstat, and
  # the diff. The rest is text.
  Patch =
    Data.define(:author, :date, :subject, :summary, :message, :changes) do
      # reading: a GitReading.
      # subject: the subject as it was sent.
      # In what is text, bytes that aren't UTF-8 are replaced.
      def self.of(reading, subject:)
        new(
          author: Author.of(reading.name.scrub, reading.address.scrub),
          date: reading.date.scrub,
          subject: subject.scrub,
          summary: reading.subject.scrub,
          message: reading.message.scrub,
          changes: reading.changes,
        )
      end

      # A patch of which only the message is known.
      def self.unread(message)
        author = Author.new(name: "", address: "")
        new(author: author, date: "", subject: "", summary: "", message: message, changes: "")
      end

      def initialize(changes:, **text) = super(changes: changes.b, **text)

      # The summary, a blank line, and the message, with no blank line at either end.
      def commit_message
        # Stryker disable next-line MethodExpression: \A matches once, so sub and gsub agree
        text = message.sub(/\A(?:[ \t]*\n)+/, "").rstrip
        [summary, text].reject(&:empty?).join("\n\n")
      end

      # The end of a line of a file in the diff, when the file has CRLF line endings.
      CRLF = /^([ +\\-].*)\r$/

      # The `---` line, which separates the message from what Git applies.
      SEPARATOR = /\A---[ \t\r]*\n/n

      # What Git applies, as text: bytes that aren't UTF-8 are replaced. It has neither
      # the `---` line, nor the carriage returns at the end of the files' lines, nor the
      # bytes of an attached file.
      def shown_diff
        # Stryker disable next-line MethodExpression: SEPARATOR starts with \A, so sub and gsub agree
        text = Attachment.cut_from(changes).sub(SEPARATOR, "")
        text.force_encoding(Encoding::UTF_8).scrub.gsub(CRLF, '\1')
      end

      # What comes before the first file's changes in the diff.
      def diffstat = shown_diff.partition(/^diff --git /).first.rstrip
    end
end
