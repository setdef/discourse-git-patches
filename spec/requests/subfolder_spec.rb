# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe GitPatches::PatchesController do
  fab!(:patch_post) { Fabricate(:post, via_email: true) }

  before do
    enable_current_plugin
    set_subfolder "/community"
    patch_post.custom_fields["git_patch"] = FixtureEmail.saved(:single)
    patch_post.save_custom_fields
  end

  it "serves a forum in a subfolder, at the address in the note" do
    processor = CookedPostProcessor.new(patch_post)
    processor.post_process
    link = Nokogiri::HTML5.fragment(processor.html).at("p.git-patches-apply a")["href"]

    expect(link).to end_with("/community/git-patches/#{patch_post.id}.patch")
    # config.ru maps the subfolder, which moves it from the path to SCRIPT_NAME.
    get URI(link).path.delete_prefix("/community"), env: { "SCRIPT_NAME" => "/community" }
    expect(response.status).to eq(200)
    expect(response.body).to include("diff --git")
  end
end
