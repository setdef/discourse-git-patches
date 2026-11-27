# frozen_string_literal: true

module GitPatches
  # Reads a patch out of an email with the mail gem: the decoded From, Date,
  # and Subject headers and the plain-text part. The receiver and the patch
  # download both read patches here, so a post and its patch file agree.
  module MailReader
    # mail: a Mail::Message, or the raw text of an email.
    # Returns the Patch the email carries, or nil.
    def self.patch(mail)
      return if mail.blank?
      mail = Mail.new(mail) if mail.is_a?(String)
      text = email_text(mail)
      text && Patch.from_email(text)
    end

    def self.email_text(mail)
      part = plain_text_part(mail)
      return unless part
      EmailText.new(
        from: mail[:from]&.decoded,
        date: mail[:date]&.unparsed_value&.to_s,
        subject: mail.subject,
        body: utf8(part.decoded),
      )
    end

    def self.plain_text_part(mail)
      return mail.text_part if mail.multipart?
      mail if mail.mime_type.nil? || mail.mime_type == "text/plain"
    end

    def self.utf8(text)
      text = text.dup.force_encoding(Encoding::UTF_8) unless text.encoding == Encoding::UTF_8
      text.scrub
    end

    private_class_method :email_text, :plain_text_part, :utf8
  end
end
