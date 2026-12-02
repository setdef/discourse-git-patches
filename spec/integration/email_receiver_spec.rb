# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe Email::Receiver do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
  end

  def deliver(fixture) = described_class.new(FixtureEmail.raw(fixture)).process!

  def cooked(post) = Nokogiri::HTML5.fragment(post.cooked)

  def code_in(post) = cooked(post).css("pre code")

  def patch_of(fixture) = FixtureEmail.patch(fixture)

  def diff_of(fixture) = patch_of(fixture).shown_diff

  # Discourse's own select_body, as it reads the email with this plugin off.
  def discourse_body(fixture)
    SiteSetting.git_patches_enabled = false
    described_class.new(FixtureEmail.raw(fixture)).send(:select_body)
  ensure
    SiteSetting.git_patches_enabled = true
  end

  describe "the method this plugin hooks" do
    it "is Discourse's private select_body, which takes no arguments" do
      original = described_class.instance_method(:select_body).super_method
      expect(original.owner).to eq(described_class)
      expect(original.arity).to eq(0)
      expect(described_class.private_method_defined?(:select_body)).to be(true)
    end

    it "returns the text, the elided text, and the format it is replaced with" do
      text, elided, format = discourse_body(:reply)
      expect([text, elided]).to all(be_a(String))
      expect(format).to eq(described_class.formats[:plaintext])
    end
  end

  describe "an email that carries a patch" do
    it "becomes a new topic whose post is the patch untrimmed" do
      post = deliver(:single)

      expect(post.topic.title).to eq("[PATCH] Greet by name")
      expect(post.raw).to eq(<<~RAW + diff_of(:single) + "```")
        ```text
        Greet by name

        A greeting reads warmer with the reader's name in it.

        Signed-off-by: Ada Example <ada@example.com>
        ```

        <p>Author: Ada Example</p>

        ```diff
      RAW
    end

    it "is cooked into a text block that holds the commit message and a diff block that holds the diff" do
      code = code_in(deliver(:single))
      expect(code.map { |block| block["class"] }).to eq(%w[lang-plaintext lang-diff])
      expect(code.first.text).to eq("#{patch_of(:single).commit_message}\n")
      expect(code.last.text).to eq(diff_of(:single))
    end

    it "keeps a diff with backtick and tilde fences inside one block" do
      code = code_in(deliver(:fences))
      expect(code.size).to eq(2)
      expect(code.last.text).to eq(diff_of(:fences))
    end

    it "names the author from the in-body From: line, by name only" do
      post = deliver(:other_author)
      paragraphs = cooked(post).css("p").map(&:text)
      expect(paragraphs).to eq(["Author: Zoë Example"])
      expect(post.user.email).to eq("ada@example.com")
    end

    it "becomes a reply when it answers a cover letter in a mailing list mirror" do
      category.update!(mailinglist_mirror: true)
      cover = deliver(:cover_letter)
      member = deliver(:series_member)

      expect(member.topic_id).to eq(cover.topic_id)
      expect(member.raw).to start_with(
        "```text\nDocument the greeting\n```\n\n<p>Author: Ada Example</p>\n\n````diff\n",
      )
      expect(code_in(member).last.text).to eq(diff_of(:series_member))
    end

    it "is refused from an account, as any email is, when its post is longer than a post may be" do
      Fabricate(
        :user,
        email: "ada@example.com",
        trust_level: TrustLevel[4],
        refresh_auto_groups: true,
      )
      SiteSetting.max_post_length = 200
      expect { deliver(:single) }.to raise_error(Email::Receiver::InvalidPost)
    end

    it "is left to Discourse when someone forwards it" do
      mail =
        "From: Ada Example <ada@example.com>\nTo: patches@example.com\n" \
          "Subject: Fwd: [PATCH] Greet by name\n\nSee this patch, please.\n\n" \
          "---------- Forwarded message ----------\nFrom: Eve <eve@example.com>\n" \
          "Subject: [PATCH] Greet by name\nTo: ada@example.com\n\n" + FixtureEmail.body(:single)
      described_class.new(mail).process!
      expect(Post.where(via_email: true).pluck(:raw).join).not_to include("```diff")
    end

    it "is trimmed as before when the plugin is off" do
      SiteSetting.git_patches_enabled = false
      expect(deliver(:single).raw).not_to include("diff --git")
    end
  end

  describe "a patch whose commit message and author's name are written in markup" do
    fab!(:reviewer) { Fabricate(:user, username: "reviewer", email: "cy@example.com") }
    fab!(:announcements) { Fabricate(:category, name: "Announcements", slug: "announcements") }

    before do
      Jobs.run_immediately!
      stub_request(:any, %r{\Ahttps://example\.com/}).to_return(status: 404)
    end

    it "is posted from a stranger, not held for review as a post with an image is" do
      expect(deliver(:markup)).to be_a(Post)
    end

    context "when someone whose posts no one reviews sends it" do
      fab!(:ada) do
        Fabricate(
          :user,
          email: "ada@example.com",
          trust_level: TrustLevel[4],
          refresh_auto_groups: true,
        )
      end

      # The post as cooked, without the note this plugin adds under it.
      def body_of(post)
        cooked(post.reload).tap { |doc| doc.css("p.git-patches-apply").remove }
      end

      it "shows the commit message in a text block, character for character" do
        code = code_in(deliver(:markup))
        expect(code.first["class"]).to eq("lang-plaintext")
        expect(code.first.text).to eq("#{patch_of(:markup).commit_message}\n")
      end

      it "keeps the diff whole in a diff block of its own" do
        code = code_in(deliver(:markup))
        expect(code.size).to eq(2)
        expect(code.last["class"]).to eq("lang-diff")
        expect(code.last.text).to eq(diff_of(:markup))
      end

      it "shows the author's name as written" do
        paragraphs = body_of(deliver(:markup)).css("p").map(&:text)
        expect(paragraphs).to eq(["Author: Zoë :smile: *Example* [b]bold[/b] #announcements"])
      end

      it "makes no heading, quote, emphasis, link, image, BBCode, emoji, mention, or hashtag of either" do
        made =
          body_of(deliver(:markup)).css(
            "h1, blockquote, em, strong, b, i, a, img, aside, details, .mention, .hashtag-raw",
          )
        expect(made.map(&:to_html)).to eq([])
      end

      it "notifies no one it names" do
        deliver(:markup)
        expect(Notification.where(user: reviewer)).to be_empty
      end

      it "fetches no URL it names, for a onebox or an image" do
        deliver(:markup)
        expect(a_request(:any, %r{\Ahttps://example\.com/})).not_to have_been_made
      end
    end
  end

  describe "an email that carries no patch" do
    it "gets the body Discourse gives a cover letter" do
      expect(described_class.new(FixtureEmail.raw(:cover_letter)).send(:select_body)).to eq(
        discourse_body(:cover_letter),
      )
    end

    it "gets the body Discourse gives a reply, with the quoted text trimmed" do
      body = described_class.new(FixtureEmail.raw(:reply)).send(:select_body)
      expect(body).to eq(discourse_body(:reply))
      expect(body.first).not_to include("> diff --git")
    end
  end
end
