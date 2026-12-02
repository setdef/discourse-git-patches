# frozen_string_literal: true

require_relative "../lib/fixture_email"

# What an admin or a moderator can do to a forum that takes patches, on purpose
# or by accident.
RSpec.describe "A forum that takes patches" do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end
  fab!(:admin)

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
    stub_request(:any, /.*/).to_return(status: 404)
  end

  def new_account
    SiteSetting.email_in_allowed_groups = Group::AUTO_GROUPS[:trust_level_0].to_s
    Fabricate(:user, email: "ada@example.com", trust_level: 0, refresh_auto_groups: true)
  end

  def deliver(fixture = :single) = FixtureEmail.receiver(FixtureEmail.raw(fixture)).process!

  def patch_in(post) = GitPatches::SavedPatch.of(Post.find(post.id))

  def diff_shown(post) = Nokogiri::HTML5.fragment(post.reload.cooked).css("code.lang-diff").text

  def expect_whole(post) = expect(diff_shown(post)).to eq(patch_in(post).shown_diff)

  def notes(post) = Nokogiri::HTML5.fragment(post.reload.cooked).css("p.git-patches-apply")

  describe "with Discourse's settings changed" do
    # Discourse checks less of what it posts for a sender with no account, so the
    # patch comes from one whose account is too young to be trusted.
    {
      always_show_trimmed_content: true,
      autohighlight_all_code: true,
      default_locale: "ar",
      enable_emoji: false,
      enable_markdown_linkify: false,
      enable_markdown_typographer: false,
      enable_mentions: false,
      highlighted_languages: "ruby",
      incoming_email_prefer_html: true,
      login_required: true,
      max_emojis_in_title: 0,
      max_mentions_per_post: 0,
      newuser_max_attachments: 0,
      newuser_max_embedded_media: 0,
      newuser_max_links: 0,
      newuser_max_mentions_per_post: 0,
      strip_incoming_email_lines: true,
      title_prettify: false,
      traditional_markdown_linebreaks: true,
      trim_incoming_emails: false,
      unicode_usernames: true,
    }.each do |setting, value|
      it "posts a patch whole, and offers it, with #{setting} set to #{value}" do
        new_account
        SiteSetting.set(setting, value)
        post = deliver(:markup)
        expect(post.user.staged).to be(false)
        expect_whole(post)
        expect(notes(post).size).to eq(1)
      end
    end

    it "refuses a new account's patch as it refuses their other email, until an admin allows them" do
      new_account
      SiteSetting.email_in_allowed_groups = Group::AUTO_GROUPS[:trust_level_2].to_s
      expect { deliver }.to raise_error(Email::Receiver::InsufficientTrustLevelError)
    end

    it "refuses an account's patch under a title that the forum has, and takes it under another" do
      new_account
      deliver
      again = FixtureEmail.raw(:single).sub("To:", "Message-ID: <again@example.com>\nTo:")
      expect { Email::Receiver.new(again).process! }.to raise_error(
        Email::Receiver::InvalidPost,
        /title/i,
      )
      reroll = again.sub("again@", "reroll@").sub("[PATCH]", "[PATCH v2]").sub("warmer", "kinder")
      expect_whole(Email::Receiver.new(reroll).process!)
    end

    it "posts a patch whole from the system user, with staged users off" do
      SiteSetting.email_in_allow_system_user_fallback = true
      SiteSetting.enable_staged_users = false
      expect_whole(deliver)
    end

    it "posts a patch whole with the note's link on, in a category that is a mailing list mirror" do
      category.update!(mailinglist_mirror: true)
      post = deliver
      expect_whole(post)
      expect(notes(post).size).to eq(1)
    end

    it "holds a patch for review, and posts it whole with a download once it is approved" do
      category.category_setting.update!(require_topic_approval: true)
      SiteSetting.email_in_allow_system_user_fallback = true
      deliver
      reviewable = ReviewableQueuedPost.pending.last
      expect(reviewable).to be_present
      post = reviewable.perform(admin, :approve_post).created_post
      expect_whole(post)
      expect(patch_in(post)).not_to be_nil
    end

    { replace: "greeting", link: "greeting" }.each do |action, word|
      it "posts a patch whole with a watched word in it that Discourse would #{action}" do
        options = { replacement: "https://example.com/x" }
        Fabricate(:watched_word, action: WatchedWord.actions[action], word: word, **options)
        expect_whole(deliver)
      end
    end

    %w[hide quote create_replies].each do |behavior|
      it "offers no patch of an email that someone forwards, with forwarded emails set to #{behavior}" do
        SiteSetting.forwarded_emails_behaviour = behavior
        mail =
          "From: Ada Example <ada@example.com>\nTo: patches@example.com\n" \
            "Date: Tue, 3 Nov 2026 10:00:00 +0000\nMessage-ID: <f@example.com>\n" \
            "Subject: Fwd: [PATCH] Greet by name\n\nSee this patch, please.\n\n" \
            "---------- Forwarded message ----------\nFrom: Eve <eve@example.com>\n" \
            "Date: Tue, 3 Nov 2026 at 09:00\nSubject: [PATCH] Greet by name\nTo: ada@example.com\n\n" +
            FixtureEmail.body(:single)
        Email::Receiver.new(mail).process!
        posts = Post.where(via_email: true)
        expect(posts).to be_present
        expect(posts.map { |post| patch_in(post) }.compact).to be_empty
      end
    end

    it "takes a patch with a word in its diff that Discourse would block or hold in a post" do
      new_account
      { block: "Hello", require_approval: "index" }.each do |action, word|
        Fabricate(:watched_word, action: WatchedWord.actions[action], word: word)
      end
      expect_whole(deliver)
    end

    it "censors a watched word in the message, and leaves the diff as the author sent it" do
      Fabricate(:watched_word, action: WatchedWord.actions[:censor], word: "greeting")
      post = deliver
      expect(Nokogiri::HTML5.fragment(post.cooked).at("code").text).not_to include("greeting")
      expect_whole(post)
    end

    it "sends other mail on as Discourse does with email in turned off" do
      SiteSetting.email_in = false
      expect { deliver }.to raise_error(Email::Receiver::ProcessingError)
    end
  end

  # What a Discourse release could change under the plugin.
  it "loses no email when the plugin fails" do
    SiteSetting.git_patches_enabled = false
    trimmed = deliver.raw
    IncomingEmail.destroy_all
    SiteSetting.git_patches_enabled = true
    allow(Discourse).to receive(:warn_exception)
    allow(GitPatches::ForumSecrets).to receive(:in?).and_raise(NameError, "renamed")
    expect(deliver.raw).to eq(trimmed)
    expect(Discourse).to have_received(:warn_exception).with(
      an_instance_of(NameError),
      message: "Failed to read an email as a patch",
    )
  end
end
