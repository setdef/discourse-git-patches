# frozen_string_literal: true

require_relative "../lib/fixture_email"

RSpec.describe "The note under a patch's post" do
  fab!(:patch_post) { Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:single)) }

  before { enable_current_plugin }

  def notes_of(post)
    processor = CookedPostProcessor.new(post)
    processor.post_process
    Nokogiri::HTML5.fragment(processor.html).css("p.git-patches-apply")
  end

  it "links to the patch file and shows the command that applies it" do
    url = "#{Discourse.base_url}/git-patches/#{patch_post.id}.patch"
    note = notes_of(patch_post).sole

    expect(note.at("a")["href"]).to eq(url)
    expect(note.at("a").text).to eq(I18n.t("git_patches.download"))
    expect(note.at("code").text).to eq("curl -fsSL #{url} | git am")
  end

  it "is left out when the download is off" do
    SiteSetting.git_patches_public_download = false
    expect(notes_of(patch_post)).to be_empty
  end

  it "is left out of a post from an email that carries no patch" do
    reply = Fabricate(:post, via_email: true, raw_email: FixtureEmail.raw(:reply))
    expect(notes_of(reply)).to be_empty
  end

  it "is left out of a post not made from an email" do
    expect(notes_of(Fabricate(:post))).to be_empty
  end
end
