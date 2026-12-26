# frozen_string_literal: true

require_relative "../lib/fixture_email"
require_relative "../lib/unlike_utf8"

RSpec.describe GitPatches::PatchesController do
  fab!(:patch_post) { Fabricate(:post, via_email: true) }

  before do
    enable_current_plugin
    save_patch(patch_post)
  end

  def save_patch(post)
    post.custom_fields["git_patch"] = FixtureEmail.saved(:other_author)
    post.save_custom_fields
  end

  def expected_patch_file
    GitPatches::PatchFile.new(FixtureEmail.patch(:other_author)).to_s.force_encoding("UTF-8")
  end

  it "serves the patch as a file for git am" do
    get "/git-patches/#{patch_post.id}.patch"

    expect(response.status).to eq(200)
    expect(response.media_type).to eq("text/plain")
    body = response.body.dup.force_encoding(Encoding::UTF_8)
    expect(body).to eq(expected_patch_file)
    expect(body).to start_with(
      "From: Zoë Example <zoe@example.com>\nDate: Fri, 6 Nov 2026 10:00:00 +0000\n" \
        "Subject: [PATCH] Exclaim the greeting\n\n",
    )
  end

  it "serves a patch that isn't text in ASCII, which git am reads the same bytes of" do
    patch_post.custom_fields["git_patch"] = FixtureEmail.saved(:sent_latin1)
    patch_post.save_custom_fields
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.headers["Content-Type"]).to eq("text/plain; charset=utf-8")
    expect(response.body).to be_ascii_only
    sent = FixtureEmail.raw(:sent_latin1).b
    expect(UnlikeUTF8.same_commit?(sent, response.body.b)).to be(true)
  end

  it "leaves out the email's other headers" do
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.body).not_to include("To:", "MIME-Version", "Content-Type")
  end

  it "answers 404 when the forum serves no files" do
    SiteSetting.git_patches_serve_files = false
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404 when the plugin is off" do
    SiteSetting.git_patches_enabled = false
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404 to someone who can't see the post" do
    group = Fabricate(:group)
    patch_post.topic.update!(category: Fabricate(:private_category, group: group))
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end

  it "serves a post in a private category to a member who can see it" do
    group = Fabricate(:group)
    patch_post.topic.update!(category: Fabricate(:private_category, group: group))
    sign_in(Fabricate(:user).tap { |user| group.add(user) })
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(200)
  end

  it "answers 404 for a post from an email that carries no patch" do
    reply = Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:reply))
    get "/git-patches/#{reply.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404 for a post not made from an email" do
    get "/git-patches/#{Fabricate(:post).id}.patch"
    expect(response.status).to eq(404)
  end

  it "is plain text that no browser runs" do
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
    expect(response.headers["Content-Type"]).to eq("text/plain; charset=utf-8")
    expect(response.headers["Content-Disposition"]).to start_with(
      %(inline; filename="#{patch_post.id}.patch"),
    )
  end

  it "answers 404 for a post that moderators hid" do
    patch_post.hide!(PostActionType.types[:inappropriate])
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404 for a deleted post" do
    PostDestroyer.new(Fabricate(:admin), patch_post).destroy
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404 for a private message to anyone who isn't in it" do
    message = Fabricate(:private_message_post)
    save_patch(message)
    sign_in(Fabricate(:user))
    get "/git-patches/#{message.id}.patch"
    expect(response.status).to eq(404)
    sign_in(message.user)
    get "/git-patches/#{message.id}.patch"
    expect(response.status).to eq(200)
  end

  it "answers 404 for a whisper to anyone who can't read whispers" do
    whisper = Fabricate(:post, topic: patch_post.topic, post_type: Post.types[:whisper])
    save_patch(whisper)
    get "/git-patches/#{whisper.id}.patch"
    expect(response.status).to eq(404)
  end

  it "answers 404, with no login page for git am to read, to a visitor of a forum for members only" do
    SiteSetting.login_required = true
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
    expect(response.body).not_to include("zoe@example.com")
  end

  it "serves a member of a forum for members only" do
    SiteSetting.login_required = true
    sign_in(Fabricate(:user))
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(200)
  end

  it "sends a member who has yet to set up a second factor to do so, where the forum requires one" do
    SiteSetting.enforce_second_factor = "all"
    user = Fabricate(:user)
    sign_in(user)
    get "/git-patches/#{patch_post.id}.patch"
    expect(response).to redirect_to("/u/#{user.username}/preferences/second-factor")
  end

  it "answers 404 once the author deletes the post" do
    reply = Fabricate(:post, topic: patch_post.topic)
    save_patch(reply)
    PostDestroyer.new(reply.user, reply).destroy
    get "/git-patches/#{reply.id}.patch"
    expect(response.status).to eq(404)
  end

  %w[0 99999999999999999999999999 -1 1%00 1;ls ..%2F..%2Fetc%2Fpasswd 1.patch%0A].each do |id|
    it "answers 404 for a post ID of #{id}" do
      get "/git-patches/#{id}.patch"
      expect(response.status).to eq(404)
    end
  end

  it "gives a browser asking for JSON or HTML the same file" do
    get "/git-patches/#{patch_post.id}.patch", headers: { "Accept" => "application/json" }
    expect(response.media_type).to eq("text/plain")
  end

  it "serves the patch that arrived, whatever the post's text and email have become" do
    patch_post.update_columns(raw: "Other text", raw_email: nil)
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.body.dup.force_encoding(Encoding::UTF_8)).to eq(expected_patch_file)
  end

  it "answers 404 for a hidden reply, and serves it to a moderator" do
    reply = Fabricate(:post, topic: patch_post.topic)
    save_patch(reply)
    reply.hide!(PostActionType.types[:inappropriate])
    get "/git-patches/#{reply.id}.patch"
    expect(response.status).to eq(404)
    sign_in(Fabricate(:moderator))
    get "/git-patches/#{reply.id}.patch"
    expect(response.status).to eq(200)
  end

  it "answers 404 for a post in a deleted topic" do
    reply = Fabricate(:post, topic: patch_post.topic)
    save_patch(reply)
    patch_post.topic.trash!(Fabricate(:admin))
    get "/git-patches/#{reply.id}.patch"
    expect(response.status).to eq(404)
  end

  it "lets no cache keep a patch that only some people can see" do
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.headers["Cache-Control"]).to include("no-store")
  end

  it "saves no patch that someone sends with a post" do
    sign_in(Fabricate(:admin, refresh_auto_groups: true))
    field = { "git_patch" => FixtureEmail.saved(:other_author) }
    raw = "A post that has no patch in it, and wants one"
    post "/posts.json",
         params: {
           raw: raw,
           title: "A topic that has no patch in it",
           custom_fields: field,
           git_patch: field,
         }
    expect(response.status).to eq(200)
    expect(GitPatches::SavedPatch.of(Post.find_by(raw: raw))).to be_nil
  end

  it "answers only GET" do
    post "/git-patches/#{patch_post.id}.patch"
    expect(response.status).to eq(404)
  end
end
