# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe Jobs::GitPatchesRedrawOldNotes do
  before { enable_current_plugin }

  # What v0.1.1 drew under the post of a patch.
  def old_note(post)
    url = "#{Discourse.base_url}/git-patches/#{post.id}.patch"
    command = "curl -sL #{url} | git am"
    %(<p class="git-patches-apply"><a href="#{url}">Download this patch</a>: <code>#{command}</code></p>)
  end

  def noted_post(**columns)
    raw_email = FixtureEmail.raw(:single)
    post = Fabricate(:post, via_email: true, raw_email: raw_email, raw: "Greet by name")
    post.update_columns(cooked: "#{post.cooked}#{old_note(post)}", **columns)
    post
  end

  def save(post, values)
    post.custom_fields[GitPatches::SavedPatch::FIELD] = values
    post.save_custom_fields
  end

  def run = described_class.new.execute({})

  it "cooks a post with an old note again, and changes nothing else" do
    post = noted_post
    run
    post.reload
    expect(post.cooked).to eq(post.cook(post.raw, topic_id: post.topic_id))
    expect([post.raw, post.version, post.revisions.count]).to eq(["Greet by name", 1, 0])
  end

  it "cooks a deleted post with an old note again" do
    posts = [noted_post(deleted_at: Time.zone.now), noted_post(user_deleted: true)]
    run
    cooked = posts.map { |post| Post.with_deleted.find(post.id).cooked }
    expect(cooked.grep(/git-patches-apply/)).to be_empty
  end

  it "leaves every post with a saved patch, or without an old note" do
    with_patch =
      noted_post.tap { |post| save(post, GitPatches::SavedPatch.dump(FixtureEmail.patch(:single))) }
    with_reason = noted_post.tap { |post| save(post, { "problem" => "converted" }) }
    not_emailed = noted_post(via_email: false)
    without_note =
      Fabricate(:post, via_email: true).tap { |post| post.update_columns(cooked: "<p>Old</p>") }
    posts = [with_patch, with_reason, not_emailed, without_note]
    before = posts.map(&:cooked)
    run
    expect(posts.map { |post| post.reload.cooked }).to eq(before)
  end

  it "waits for the plugin to be on, and then runs once" do
    post = noted_post
    SiteSetting.git_patches_enabled = false
    run
    expect(post.reload.cooked).to include("git-patches-apply")
    expect(OnceoffLog.where(job_name: "GitPatchesRedrawOldNotes")).to be_empty

    SiteSetting.git_patches_enabled = true
    run
    expect(post.reload.cooked).not_to include("git-patches-apply")
    later = noted_post
    run
    expect(later.reload.cooked).to include("git-patches-apply")
  end
end
