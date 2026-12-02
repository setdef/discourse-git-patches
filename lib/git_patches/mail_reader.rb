# frozen_string_literal: true

require_relative "format_patch_text"
require_relative "patch_reader"

module GitPatches
  # Finds a patch in the plain text of an email, and has it read.
  module MailReader
    # email: the email, as Discourse has it.
    # Returns the EmailedPatch that the email carries, or nil.
    def self.read(email)
      text = text_in(Mail.new(email))
      PatchReader.new(text.message).read(email) if text&.patch?
    end

    # Returns the Patch that the email carries and that can be offered, or nil.
    def self.patch(...) = read(...)&.offered

    def self.text_in(mail)
      part = plain_text_part(mail)
      part && FormatPatchText.new(part.body.decoded)
    end

    def self.plain_text_part(mail)
      return mail.text_part if mail.multipart?
      mail if mail.mime_type.nil? || mail.mime_type == "text/plain"
    end

    private_class_method :text_in, :plain_text_part
  end
end
