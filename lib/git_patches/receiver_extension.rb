# frozen_string_literal: true

module GitPatches
  # Prepended to Email::Receiver. Its select_body returns the body of every
  # post Discourse makes from an email, as [text, elided text, format], after
  # trimming the email. For an email that carries a patch that can be offered,
  # this returns the untrimmed PatchPost instead. Every other email goes to
  # Discourse's own select_body, trimmed as before, and so does any that the
  # plugin fails on.
  module ReceiverExtension
    BYLINE = ->(name) { I18n.t("git_patches.byline", name: name) }

    private

    def select_body(...)
      patch = carried_patch if SiteSetting.git_patches_enabled && !is_bounce?
      return super unless patch
      [PatchPost.new(patch, byline: BYLINE).to_s, "", ::Email::Receiver.formats[:plaintext]]
    end

    # The patch the email carries, or nil when it carries none, is a forwarded one,
    # or can't be offered. An error is logged, and loses no email.
    def carried_patch
      return if has_been_forwarded?
      emailed = MailReader.read(raw_email)
      return if emailed.nil?
      report(emailed.error) if emailed.error
      emailed.offered
    rescue StandardError => e
      report(e)
      nil
    end

    def report(error)
      Discourse.warn_exception(error, message: "Failed to read an email as a patch")
    end
  end
end
