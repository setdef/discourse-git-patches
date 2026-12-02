# frozen_string_literal: true

module GitPatches
  # Prepended to Admin::EmailController, whose handle_mail takes the emails that a
  # mail server delivers, and queues them. It adds them to DeliveredEmails first. An
  # email that it fails on is queued as before.
  module DeliveryExtension
    def handle_mail
      remember_delivery if SiteSetting.git_patches_enabled
      super
    end

    private

    # Only this parameter has the bytes of the email. The other has text, which
    # whatever posts it may have converted.
    def remember_delivery
      encoded = params[:email_encoded]
      return if encoded.blank?
      DeliveredEmails.new(Discourse.redis).add(Base64.strict_decode64(encoded))
    rescue StandardError => e
      Discourse.warn_exception(e, message: "Failed to remember how an email arrived")
    end
  end
end
