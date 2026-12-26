# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe Jobs::GitPatchesRewriteMovedMessages do
  before { enable_current_plugin }

  let(:patch) { FixtureEmail.patch(:single) }

  # The text of a new post of the patch.
  def as_sent(message = patch.commit_message) = "```text\n#{message}\n```"

  # A post of the patch, which v0.1.0 made, after an upgrade took its diff and its
  # author line out of its text. What is left is the commit message, as Markdown.
  def moved_post(raw = patch.commit_message, saved: GitPatches::SavedPatch.dump(patch), **columns)
    post = Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:single), raw: raw)
    post.custom_fields[GitPatches::SavedPatch::FIELD] = saved
    post.save_custom_fields
    post.update_columns(columns) if columns.any?
    post
  end

  def run = described_class.new.execute({})

  it "gives a post that is the commit message as v0.1.0 posted it the text of a new post" do
    post = moved_post
    run
    post.reload
    expect(post.raw).to eq(as_sent)
    html = Nokogiri::HTML5.fragment(post.cooked)
    expect(html.css("code.lang-plaintext").map(&:text)).to eq(["#{patch.commit_message}\n"])
    expect(html.css("code.lang-diff").map(&:text)).to eq([patch.shown_diff])
    expect([post.version, post.revisions.count]).to eq([1, 0])
  end

  it "leaves a post whose text someone changed, or that has the text of a new post" do
    message = patch.commit_message
    texts = [
      "#{message}\n\nApplied, thank you.",
      message.sub("reads warmer", "is warmer"),
      patch.summary,
      as_sent,
    ]
    posts = texts.map { |text| moved_post(text) }
    run
    expect(posts.map { |post| post.reload.raw }).to eq(texts)
  end

  it "leaves the spaces of a text that someone changed, though Discourse would take them away" do
    text = "Applied, thank you.\u00A0 \n"
    post = moved_post(raw: text)
    run
    expect(post.reload.raw).to eq(text)
  end

  it "leaves a post with no saved patch, or one whose author deleted it" do
    message = patch.commit_message
    posts = [
      moved_post(saved: { "problem" => "converted" }),
      moved_post(user_deleted: true),
      Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:single), raw: message),
    ]
    run
    expect(posts.map { |post| post.reload.raw }).to all(eq(message))
  end

  # v0.1.0 took the spaces from the start of a message, and Discourse kept a plain
  # space in place of a no-break space.
  it "knows the message as Discourse kept it" do
    message = "  A greeting reads\u00A0warmer with the reader's name in it."
    saved = GitPatches::SavedPatch.dump(patch.with(summary: "", message: message))
    post = moved_post("A greeting reads warmer with the reader's name in it.", saved: saved)
    run
    expect(post.reload.raw).to eq(as_sent(message.tr("\u00A0", " ")))
  end

  it "has the sentence of a new post under a message too short for a post" do
    SiteSetting.min_post_length = 200
    post = moved_post
    run
    expect(post.reload.raw).to eq("#{as_sent}\nThis patch was sent by email.")
  end

  it "waits for the plugin to be on, and then runs once" do
    post = moved_post
    SiteSetting.git_patches_enabled = false
    run
    expect(post.reload.raw).to eq(patch.commit_message)
    expect(OnceoffLog.where(job_name: "GitPatchesRewriteMovedMessages")).to be_empty

    SiteSetting.git_patches_enabled = true
    run
    expect(post.reload.raw).to eq(as_sent)
    later = moved_post
    run
    expect(later.reload.raw).to eq(patch.commit_message)
  end
end
