# frozen_string_literal: true

module GitPatches
  # Saves the patches of posts that were made from email with no saved patch:
  # before the plugin was installed, by a version that put the diff in the post's
  # text, or while Git wasn't working. It takes that diff out of the text, unless
  # someone has changed it. A commit message that v0.1.0 posted as Markdown,
  # which Discourse shows as prose, gets the text of a new post of the patch.
  class Backfill
    BYLINE = /(?:^(?:<p>)?Author: [^\n]*\n\n)?/

    # Yields each post to save a patch with, and the patch.
    #
    # left: a callable that gets each post to leave as it is, though its email has a
    # patch, and the reason that the patch can't be offered.
    def each(left: ->(_post, _problem) {})
      posts.find_each do |post|
        next unless (emailed = emailed_in(post))
        problem = SavedPatch.problem_with(emailed)
        problem ? left.call(post, problem) : yield(post, emailed.patch)
      end
    end

    # Whether the post's text has the diff, as v0.1.0 and v0.1.1 posted it.
    def posted_whole?(post, patch) = post.raw.match?(posted_diff(patch))

    def save(post, patch)
      post.custom_fields[SavedPatch::FIELD] = SavedPatch.dump(
        patch,
        author_id: author_id(post, patch),
      )
      post.save_custom_fields
      revise(post, text_without_diff(post, patch))
      post.rebake!
    end

    # Gives the post the text of a new post of the patch, if its text is the commit
    # message as v0.1.0 posted it, and nothing else.
    def rewrite_message(post, patch)
      text = as_sent(post.raw, patch)
      revise(post, text) unless text == post.raw
    end

    private

    def posts
      saved = SavedPatch.fields.where.not(id: SavedPatch.fields_with_problem(:git)).select(:post_id)
      Post
        .where(via_email: true, user_deleted: false, post_type: Post.types[:regular])
        .where("raw_email IS NOT NULL")
        .where.not(id: saved)
    end

    def emailed_in(post)
      return if ::Email::Receiver.new(post.raw_email).has_been_forwarded?
      emailed = MailReader.read(post.raw_email)
      raise emailed.error if emailed&.error
      emailed unless emailed.nil? || ForumSecrets.in?(emailed.patch)
    rescue StandardError => e
      Discourse.warn_exception(e, message: "Failed to read the email of post #{post.id} as a patch")
      nil
    end

    def author_id(post, patch)
      post.user_id if post.user&.email.to_s.casecmp?(patch.author.address)
    end

    def text_without_diff(post, patch)
      text = as_sent(post.raw.sub(posted_diff(patch), "").strip, patch)
      text.presence || I18n.t("git_patches.by_email")
    end

    def posted_diff(patch)
      block = CodeBlock.new(patch.shown_diff, language: "diff").to_s.chomp
      /#{BYLINE}^#{Regexp.escape(TextCleaner.normalize_whitespaces(block))}$/
    end

    # A text that someone has changed in any way stays as it is.
    def as_sent(text, patch)
      text == posted_message(patch) ? ReceiverExtension.post_text(patch) : text
    end

    # v0.1.0 posted the message with no space at either end, and Discourse kept a
    # plain space in place of each other kind.
    def posted_message(patch) = TextCleaner.normalize_whitespaces(patch.commit_message).strip

    def revise(post, text)
      # The forum can have blocked a word since it took the post. Validation would then
      # leave the diff in the text, beside the one that the plugin draws.
      options = { skip_revision: true, skip_validations: true }
      PostRevisor.new(post).revise!(Discourse.system_user, { raw: text }, options)
    end
  end
end
