# frozen_string_literal: true

module GitPatches
  # Prepended to Email::Receiver. For an email that carries a patch, its
  # select_body, which returns the body of the post as [text, elided text,
  # format], returns the commit message in place of the email as Discourse
  # trims it, and its create_post_with_attachments saves the patch with the post.
  # Its process! has the patch wait when a limit of Discourse's keeps back the post.
  # Every other email goes to Discourse, trimmed as before, and so does any that
  # the plugin fails on.
  module ReceiverExtension
    # The text of the post that the patch arrives in, on this forum.
    def self.post_text(patch)
      shortest = [SiteSetting.min_first_post_length, SiteSetting.min_post_length].max
      lengths = shortest..SiteSetting.max_post_length
      PostText.new(patch, lengths: lengths, filler: I18n.t("git_patches.by_email")).to_s
    end

    def initialize(mail_string, opts = {})
      super
      delivered = DeliveredEmails.new(Discourse.redis)
      @arrival = Arrival.new(bytes: mail_string, source: opts[:source], delivered: delivered)
      @waiting = opts[:git_patches_waiting]
    end

    # Has a patch wait, or refuses it, in place of raising the error of a limit.
    def process!
      @waiting ? @waiting.try_again(raw_email) { super() } : super
    rescue WaitingEmail::OthersWait
      WaitingEmail.of(@arrival, mail).wait_until(Time.zone.now, incoming_email)
    rescue RateLimiter::LimitExceeded => e
      raise unless @waiting || @emailed_patch
      (@waiting || WaitingEmail.of(@arrival, mail)).wait_for(e, incoming_email)
    end

    # Notes the record of a further try with the email that waits, so that a try after this
    # one can remove it. Any other record is of a copy of the email.
    def create_incoming_email
      return super unless @waiting
      WaitingEmail.transaction do
        super.tap { |record| @waiting.update_columns(incoming_email_id: record.id) }
      end
    end

    # Discourse makes the posts of the email inside a forwarded one through here
    # too, with other text.
    def create_post_with_attachments(options = {})
      if @git_patch_text && options[:raw].to_s.include?(@git_patch_text)
        others = WaitingEmail.where(user_id: options[:user].id)
        raise WaitingEmail::OthersWait if !@waiting && others.exists?
        author_id = options[:user].id if @emailed_patch.patch.author.address.casecmp?(
          from_email.to_s,
        )
        saved = SavedPatch.dump_emailed(@emailed_patch, author_id: author_id)
        options = options.merge(custom_fields: { SavedPatch::FIELD => saved })
      end
      super(options)
    end

    private

    def select_body(...)
      @emailed_patch = carried_patch if SiteSetting.git_patches_enabled && !is_bounce?
      return super unless @emailed_patch
      @git_patch_text = ReceiverExtension.post_text(@emailed_patch.patch)
      [@git_patch_text.dup, "", ::Email::Receiver.formats[:plaintext]]
    end

    # The patch the email carries, or nil when it carries none, is a forwarded one,
    # or has a secret that Discourse trims away. An error is logged, and loses no email.
    def carried_patch
      return if has_been_forwarded?
      emailed = MailReader.read(raw_email, @arrival)
      return if emailed.nil? || ForumSecrets.in?(emailed.patch)
      report(emailed.error) if emailed.error
      emailed
    rescue StandardError => e
      report(e)
      nil
    end

    def report(error)
      Discourse.warn_exception(error, message: "Failed to read an email as a patch")
    end
  end
end
