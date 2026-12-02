# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe "The link under a patch's post" do
  fab!(:patch_post) { Fabricate(:post, via_email: true) }

  before do
    enable_current_plugin
    patch_post.custom_fields["git_patch"] = FixtureEmail.saved(:single)
    patch_post.save_custom_fields
    patch_post.rebake!
  end

  it "opens the patch file, not a page of the forum" do
    visit patch_post.url
    file = window_opened_by { click_link I18n.t("git_patches.file") }

    within_window(file) { expect(page).to have_text("Subject: [PATCH] Greet by name") }
  end
end
