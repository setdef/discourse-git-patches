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

  def code_in(post) = Nokogiri::HTML5.fragment(post.cooked).css("pre code")

  def diff_of(fixture) = GitPatches::Patch.from_email(FixtureEmail.load(fixture)).diff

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
        Greet by name

        A greeting reads warmer with the reader's name in it.

        Signed-off-by: Ada Example <ada@example.com>

        Author: Ada Example

        ```diff
      RAW
    end

    it "is cooked into a diff block that holds the diff byte for byte" do
      code = code_in(deliver(:single))
      expect(code.size).to eq(1)
      expect(code.first["class"]).to eq("lang-diff")
      expect(code.first.text).to eq(diff_of(:single))
    end

    it "keeps a diff with backtick and tilde fences inside one block" do
      code = code_in(deliver(:fences))
      expect(code.size).to eq(1)
      expect(code.first.text).to eq(diff_of(:fences))
    end

    it "names the author from the in-body From: line, by name only" do
      post = deliver(:other_author)
      expect(post.raw).to include("\n\nAuthor: Zoë Example\n\n")
      expect(post.raw).not_to include("zoe@example.com>\n\n```")
      expect(post.user.email).to eq("ada@example.com")
    end

    it "becomes a reply when it answers a cover letter in a mailing list mirror" do
      category.update!(mailinglist_mirror: true)
      cover = deliver(:cover_letter)
      member = deliver(:series_member)

      expect(member.topic_id).to eq(cover.topic_id)
      expect(member.raw).to start_with("Document the greeting\n\nAuthor: Ada Example\n\n````diff\n")
      expect(code_in(member).first.text).to eq(diff_of(:series_member))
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

    it "is trimmed as before when the plugin is off" do
      SiteSetting.git_patches_enabled = false
      expect(deliver(:single).raw).not_to include("diff --git")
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
