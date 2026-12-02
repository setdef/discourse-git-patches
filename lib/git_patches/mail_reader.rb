# frozen_string_literal: true

require_relative "arrival"
require_relative "delivered_emails"
require_relative "format_patch_text"
require_relative "patch_reader"

module GitPatches
  # Finds a patch in the plain text of an email, and has it read.
  module MailReader
    # email: the email, as Discourse has it.
    # arrival: the Arrival of the email. By default, nobody knows how it came.
    # Returns the EmailedPatch that the email carries, or nil.
    def self.read(email, arrival = Arrival.new(bytes: email))
      text = text_in(Mail.new(email))
      patch_of(arrival, PatchReader.new(text.message)) if text&.patch?
    end

    # Returns the Patch that the email carries and that can be offered, or nil.
    def self.patch(...) = read(...)&.offered

    def self.patch_of(arrival, reader)
      sent = arrival.sent
      sent ? reader.read(sent) : reader.unread(:converted)
    rescue DeliveredEmails::Failed => e
      reader.unread(:converted, error: e)
    end

    def self.text_in(mail)
      part = plain_text_part(mail)
      part && FormatPatchText.new(part.body.decoded)
    end

    def self.plain_text_part(mail)
      return mail.text_part if mail.multipart?
      mail if mail.mime_type.nil? || mail.mime_type == "text/plain"
    end

    private_class_method :patch_of, :text_in, :plain_text_part
  end
end
