# frozen_string_literal: true

module GitPatches
  # Prepended to Email::Receiver. Its select_body returns the body of every
  # post Discourse makes from an email, as [text, elided text, format], after
  # trimming the email. For an email that carries a patch, this returns the
  # untrimmed PatchPost instead; every other email goes to Discourse's own
  # select_body, trimmed as before.
  module ReceiverExtension
    BYLINE = ->(name) { I18n.t("git_patches.byline", name: name) }

    private

    def select_body(...)
      return super unless SiteSetting.git_patches_enabled
      patch = MailReader.patch(@mail)
      return super unless patch
      [PatchPost.new(patch, byline: BYLINE).to_s, "", ::Email::Receiver.formats[:plaintext]]
    end
  end
end
