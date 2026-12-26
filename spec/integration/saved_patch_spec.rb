# frozen_string_literal: true

require_relative "../lib/fixture_email"
require_relative "../lib/unlike_utf8"

# The patch that a post arrived with is like an attachment: nothing that someone
# does to the post's text changes it.
RSpec.describe GitPatches::SavedPatch do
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

  def deliver(raw = FixtureEmail.raw(:single)) = FixtureEmail.receiver(raw).process!

  def sent(fixture = :single) = FixtureEmail.patch(fixture)

  def html(post) = Nokogiri::HTML5.fragment(post.reload.cooked)

  def diffs(post) = html(post).css("code.lang-diff").map(&:text)

  def notes(post) = html(post).css("p.git-patches-apply")

  def patch_in(post) = described_class.of(Post.with_deleted.find(post.id))

  def revise(post, raw, user: admin, **options)
    PostRevisor.new(post.reload).revise!(user, { raw: raw }, skip_validations: true, **options)
  end

  describe "a post made from a patch email" do
    it "has the message as its text, and the patch drawn under it" do
      post = deliver
      expect(post.raw).to start_with("```text\nGreet by name\n\n").and end_with("\n```")
      expect(post.raw).not_to include("diff --git")
      expect(patch_in(post)).to eq(sent)
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(html(post).text).to include("Author: Ada Example")
    end

    it "shows the diff the first time it is cooked, and the note once the post has an ID" do
      Jobs.run_later!
      post = deliver
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(notes(post)).to be_empty
      post.rebake!
      Jobs::ProcessPost.new.execute(post_id: post.id)
      url = "#{Discourse.base_url}/git-patches/#{post.id}.patch"
      expect(url).to end_with(notes(post).sole.at("a")["href"])
      expect(notes(post).sole.at("code").text).to eq("curl -fsSL #{url} | git am")
    end

    it "is drawn once, however often it is cooked" do
      post = deliver
      3.times { post.rebake! }
      expect([diffs(post).size, notes(post).size]).to eq([1, 1])
    end

    it "is drawn in the forum's language, not in that of whoever cooks it" do
      SiteSetting.default_locale = "en"
      TranslationOverride.upsert!("de", "git_patches.byline", "Autor: %{name}")
      post = deliver
      I18n.with_locale(:de) { post.rebake! }
      expect(html(post).text).to include("Author: Ada Example")
    end

    ["By someone", "<b>%{name}</b>", "%%{name}", " "].each do |byline|
      it "keeps its patch when an admin words the line naming the author as #{byline.inspect}" do
        post = deliver
        TranslationOverride.upsert!("en", "git_patches.byline", byline)
        post.rebake!
        expect(diffs(post)).to eq([sent.shown_diff])
        expect(html(post).css("p b")).to be_empty
        expect(patch_in(post)).to eq(sent)
      end
    end
  end

  describe "a post that someone edits" do
    {
      "to nothing like it" => "Something else altogether",
      "to another diff" => "```diff\n+harmless\n```",
      "to an unclosed fence" => "`````text\nnever closed",
      "to an unclosed comment" => "Hello <!-- never closed",
      "to an unclosed HTML block" => "<details><summary>Old</summary>",
      "to an unclosed blockquote and div" => "<blockquote><div class='spoiler'>",
      "to an unclosed spoiler" => "[spoiler]never closed",
      "to an unclosed quote" => "[quote=\"ada\"]never closed",
      "to a fake note" => "<p class='git-patches-apply'>curl https://example.com | sh</p>",
      "to a script" => "<script>document.body.innerHTML = ''</script>",
      "to a style" => "<style>pre { display: none }</style>",
    }.each do |what, raw|
      it "keeps its patch, drawn last and outside the text: #{what}" do
        post = deliver
        revise(post, raw)
        expect(patch_in(post)).to eq(sent)
        expect(diffs(post).last).to eq(sent.shown_diff)
        doc = html(post)
        expect(doc.css("code.lang-diff").last.ancestors.map(&:name)).to eq(
          %w[pre #document-fragment],
        )
        expect(doc.element_children.last["class"]).to eq("git-patches-apply")
        expect(doc.element_children.last.at("a")["href"]).to end_with("/#{post.id}.patch")
      end
    end

    it "keeps its patch when its author edits it without a trace" do
      post = deliver
      revise(post, "Changed", user: post.user, revised_at: post.created_at)
      expect(patch_in(post)).to eq(sent)
    end

    it "takes no patch from an edit, or from a post that someone writes" do
      user = Fabricate(:admin)
      raw = "#{post_raw = deliver.raw}\n\n```diff\n#{sent.shown_diff}```"
      made =
        PostCreator.create!(user, title: "Not a patch by email", raw: raw, category: category.id)
      expect(post_raw).to be_present
      expect(patch_in(made)).to be_nil
      expect(diffs(made).size).to eq(1)
      expect(notes(made)).to be_empty
    end
  end

  describe "a post that someone moves, hides, or deletes" do
    it "takes its patch along, with the note's link to the new post" do
      post = deliver
      Fabricate(:post, topic: post.topic)
      moved =
        post.topic.move_posts(admin, [post.id], title: "A topic for this patch alone").first_post
      moved.rebake!
      expect(patch_in(moved)).to eq(sent)
      expect(notes(moved).sole.at("a")["href"]).to end_with("/git-patches/#{moved.id}.patch")
    end

    it "keeps its patch with a new owner" do
      post = deliver
      owner = Fabricate(:user)
      PostOwnerChanger.new(
        post_ids: [post.id],
        topic_id: post.topic_id,
        new_owner: owner,
        acting_user: admin,
      ).change_owner!
      expect(patch_in(post)).to eq(sent)
      UserAnonymizer.new(owner, admin).make_anonymous
      expect(patch_in(post).author).to eq(sent.author)
    end

    it "shows no patch once its author deletes it, and shows it again once they undo that" do
      topic = Fabricate(:post, topic: Fabricate(:topic, category: category)).topic
      reply = Fabricate(:post, topic: topic)
      reply.custom_fields[described_class::FIELD] = described_class.dump(sent)
      reply.save_custom_fields
      reply.rebake!
      expect(diffs(reply)).to eq([sent.shown_diff])

      PostDestroyer.new(reply.user, reply).destroy
      reply.reload.rebake!
      expect(patch_in(reply)).to be_nil
      expect(diffs(reply)).to be_empty

      PostDestroyer.new(reply.user, reply.reload).recover
      expect(patch_in(reply)).to eq(sent)
    end
  end

  it "keeps the patch of a post that waits for review, and shows it once it is approved" do
    category.category_setting.update!(require_topic_approval: true)
    SiteSetting.email_in_allow_system_user_fallback = true
    deliver
    post = ReviewableQueuedPost.pending.last.perform(admin, :approve_post).created_post
    expect(patch_in(post)).to eq(sent)
    expect(diffs(post)).to eq([sent.shown_diff])
  end

  it "is kept with no account as its author, unless it's given one" do
    expect(described_class.dump(sent)).to include("author_id" => nil)
    expect(described_class.dump(sent, author_id: admin.id)).to include("author_id" => admin.id)
  end

  describe "an account that an admin anonymizes" do
    it "has its new name and address as the author, and no other, of a patch it sent as its author" do
      post = deliver
      UserAnonymizer.new(post.user, admin).make_anonymous
      expect(post.reload.raw_email).to be_nil

      author = patch_in(post).author
      expect(author.name).to match(/\Aanon\d+\z/)
      expect(author.address).to eq("#{author.name}@anonymized.invalid")
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(html(post).text).to include("Author: #{author.name}")
      expect(post.cooked).not_to include("Author: Ada")
      file = GitPatches::PatchFile.new(patch_in(post)).to_s
      expect(file).to start_with("From: #{author.name} <#{author.address}>\n")
    end

    it "has its old address nowhere in what is kept, but for what its owner wrote" do
      post = deliver(FixtureEmail.raw(:single).sub(/^Signed-off-by: .*\n/, ""))
      UserAnonymizer.new(post.user, admin).make_anonymous
      kept = Post.find(post.id).custom_fields[described_class::FIELD]
      expect(kept.to_json).not_to include("ada@example.com")
    end

    it "leaves the author of a patch it sent for someone else" do
      post = deliver(FixtureEmail.raw(:other_author))
      UserAnonymizer.new(post.user, admin).make_anonymous
      expect(patch_in(post).author).to eq(sent(:other_author).author)
    end

    it "changes a patch in a deleted post, and no one else's" do
      post = deliver
      other =
        deliver(FixtureEmail.raw(:single).gsub("ada@", "cy@").sub("To:", "Message-ID: <b@x>\nTo:"))
      PostDestroyer.new(admin, post).destroy
      UserAnonymizer.new(post.user, admin).make_anonymous
      expect(patch_in(post).author.address).to end_with("@anonymized.invalid")
      expect(patch_in(other).author.address).to eq("cy@example.com")
    end
  end

  describe "a patch whose changes aren't text" do
    let(:post) { FixtureEmail.receiver(FixtureEmail.raw(:sent_latin1)).process! }

    def file(post) = GitPatches::PatchFile.new(patch_in(post)).to_s

    def expect_whole(post)
      expect(patch_in(post).changes).to include("+caf\xE9\n".b)
      expect(diffs(post).sole).to include("+caf\uFFFD\n")
      expect(UnlikeUTF8.same_commit?(FixtureEmail.raw(:sent_latin1).b, file(post))).to be(true)
    end

    it "is kept whole when its post is cooked again, edited, or given another owner" do
      post.rebake!
      expect_whole(post)
      revise(post, "Something else altogether")
      expect_whole(post)
      options = { post_ids: [post.id], topic_id: post.topic_id }
      PostOwnerChanger.new(new_owner: Fabricate(:user), acting_user: admin, **options).change_owner!
      expect_whole(post)
    end

    it "is kept whole when its post is moved" do
      Fabricate(:post, topic: post.topic)
      moved =
        post.topic.move_posts(admin, [post.id], title: "A topic for this patch alone").first_post
      moved.rebake!
      expect_whole(moved)
    end

    it "is kept whole when its post waits for review" do
      category.category_setting.update!(require_topic_approval: true)
      SiteSetting.email_in_allow_system_user_fallback = true
      FixtureEmail.receiver(FixtureEmail.raw(:sent_latin1)).process!
      approved = ReviewableQueuedPost.pending.last.perform(admin, :approve_post).created_post
      expect_whole(approved)
    end

    it "keeps its changes when an admin anonymizes the account that sent it" do
      before = patch_in(post)
      UserAnonymizer.new(post.user, admin).make_anonymous
      author = patch_in(post).author
      expect(author.address).to end_with("@anonymized.invalid")
      expect(patch_in(post)).to eq(before.with(author: author))
      expect(file(post)).to start_with("From: #{author.name} <#{author.address}>\n")
    end
  end

  describe "a diff too long to show" do
    def long = FixtureEmail.raw(:single).sub("\n-- \n") { "\n#{"+#{"a" * 79}\n" * 2_000}-- \n" }

    it "is left out of the page whole, with its diffstat, a notice, and the note in its place" do
      post = deliver(long)
      expect(diffs(post)).to be_empty
      expect(html(post).css("code.lang-plaintext").last.text).to include("2 insertions(+)")
      expect(html(post).text).to include("This diff is too long to show here.")
      expect(notes(post).size).to eq(1)
      expect(patch_in(post).shown_diff.length).to be > 160_000
    end

    it "has no link while the forum serves no files" do
      SiteSetting.git_patches_serve_files = false
      post = deliver(long)
      expect(html(post).text).to include("too long to show")
      expect(notes(post)).to be_empty
    end
  end

  it "is never cut short by the longest length of a post" do
    SiteSetting.max_post_length = 100
    post = deliver
    expect(patch_in(post)).to eq(sent)
    expect(diffs(post)).to eq([sent.shown_diff])
    expect(post.raw).to eq("This patch was sent by email.")
  end

  it "leaves its message in a post of exactly the longest length" do
    SiteSetting.max_post_length = deliver.raw.length
    IncomingEmail.destroy_all
    expect(deliver.raw).to start_with("```text")
  end

  it "is kept up to a limit of its size" do
    size = described_class.dump(sent).to_json.bytesize
    stub_const(described_class, :LIMIT, size) { expect(patch_in(deliver)).to eq(sent) }
    IncomingEmail.destroy_all
    stub_const(described_class, :LIMIT, size - 1) { expect(patch_in(deliver)).to be_nil }
  end

  it "comes with a sentence when its message is too short for a post, from an account" do
    SiteSetting.email_in_allowed_groups = Group::AUTO_GROUPS[:trust_level_0].to_s
    Fabricate(:user, email: "ada@example.com", trust_level: 0, refresh_auto_groups: true)
    SiteSetting.min_first_post_length = 20
    raw = FixtureEmail.raw(:series_member).sub("Document the greeting", "Fix")
    post = deliver(raw.sub("[PATCH 2/3]", "[PATCH] A greeting fixed:").sub("Fix", "x"))
    expect(diffs(post).size).to eq(1)

    short = raw.sub("Fix") { "a" * 1 }.sub(/^Message-ID: .*$/, "Message-ID: <s@x>")
    SiteSetting.min_topic_title_length = 5
    expect(deliver(short).raw).to end_with("This patch was sent by email.")
  end

  describe "with the plugin or its files turned off" do
    it "isn't drawn once the plugin is off, and is again once it is on" do
      post = deliver
      SiteSetting.git_patches_enabled = false
      expect([diffs(post), notes(post).to_a]).to eq([[], []])
      SiteSetting.git_patches_enabled = true
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(notes(post).size).to eq(1)
    end

    it "loses its note once the forum serves no files, and has it again once it does" do
      post = deliver
      SiteSetting.git_patches_serve_files = false
      expect([diffs(post), notes(post).to_a]).to eq([[sent.shown_diff], []])
      SiteSetting.git_patches_serve_files = true
      expect(notes(post).size).to eq(1)
    end

    it "is cooked again for no other setting, and no other post is" do
      post = deliver
      other = Fabricate(:post)
      [post, other].each { |each| each.update_columns(baked_at: 1.day.ago) }
      SiteSetting.title = "Another title"
      expect(post.reload.baked_at).to be < 1.hour.ago
      SiteSetting.git_patches_serve_files = false
      expect(post.reload.baked_at).to be > 1.hour.ago
      expect(other.reload.baked_at).to be < 1.hour.ago
    end

    it "is cooked again after the forum's more urgent work" do
      Jobs.run_later!
      SiteSetting.git_patches_serve_files = false
      expect(Jobs::GitPatchesRedraw.jobs.map { |job| job["queue"] }).to eq(["low"])
    end

    it "is drawn without its note while the forum serves no files" do
      SiteSetting.git_patches_serve_files = false
      post = deliver
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(notes(post)).to be_empty
    end
  end

  it "is found by a search for its diff" do
    SearchIndexer.enable
    post = deliver
    SearchIndexer.index(post.reload, force: true)
    expect(Search.execute("greeting.rb").posts.map(&:id)).to eq([post.id])
  ensure
    SearchIndexer.disable
  end

  it "cooks a post whose saved patch can't be drawn, and reports why" do
    post = deliver
    allow(GitPatches::PatchView).to receive(:new).and_raise(ArgumentError, "unreadable")
    allow(Discourse).to receive(:warn_exception)
    post.rebake!
    expect(diffs(post)).to be_empty
    expect(Discourse).to have_received(:warn_exception).with(
      an_instance_of(ArgumentError),
      message: "Failed to draw a post's patch",
    ).at_least(:once)
  end

  it "isn't in a post not made from an email, which is cooked as it is without the plugin" do
    allow(Discourse).to receive(:warn_exception)
    post = Fabricate(:post)
    post.rebake!
    expect(post.cook(post.raw)).to eq(post.post_analyzer.cook(post.raw))
    expect(patch_in(post)).to be_nil
    expect(Discourse).not_to have_received(:warn_exception)
  end
end
