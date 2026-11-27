# frozen_string_literal: true

require_relative "author"
require_relative "format_patch_body"

module GitPatches
  # One commit, as an email in `git format-patch` form carries it.
  Patch =
    Data.define(:author, :date, :subject, :message, :diff) do
      # Returns the patch an email carries, or nil when the email isn't a patch.
      # In-body `From:`, `Date:`, and `Subject:` lines win over the email's
      # headers, as they do for `git am`.
      def self.from_email(email)
        body = FormatPatchBody.new(email.body)
        return unless body.patch?
        headers = body.headers
        new(
          author: Author.parse(headers.fetch("From", email.from)),
          date: headers.fetch("Date", email.date),
          subject: headers.fetch("Subject", email.subject),
          message: body.message,
          diff: body.diff,
        )
      end

      SUBJECT_PREFIX = /\A(?:\s*(?:re:|\[[^\]]*\]))*\s*/i

      # The subject as `git am` records it: without `Re:` and `[PATCH 2/3]`.
      def summary = subject.to_s.sub(SUBJECT_PREFIX, "").strip

      # The summary, a blank line, and the rest of the message.
      def commit_message = [summary, message].reject(&:empty?).join("\n\n")
    end
end
