# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe GitPatches::PatchesController do
  fab!(:patch_post) do
    Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:other_author))
  end

  before { enable_current_plugin }

  def expected_patch_file
    GitPatches::PatchFile.new(GitPatches::Patch.from_email(FixtureEmail.load(:other_author))).to_s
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

  it "leaves out the email's other headers" do
    get "/git-patches/#{patch_post.id}.patch"
    expect(response.body).not_to include("To:", "MIME-Version", "Content-Type")
  end

  it "answers 404 when the download is off" do
    SiteSetting.git_patches_public_download = false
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

  it "answers 404 for a post not made from an email" do
    get "/git-patches/#{Fabricate(:post).id}.patch"
    expect(response.status).to eq(404)
  end
end
