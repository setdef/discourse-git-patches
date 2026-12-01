# frozen_string_literal: true

require_relative "../../../lib/git_patches/apply_note"

RSpec.describe GitPatches::ApplyNote do
  let(:url) { "https://forum.example.com/git-patches/42.patch" }

  it "shows the command that pipes the patch file into git am" do
    expect(described_class.new(url, label: "Download").command).to eq(
      "curl -fsSL https://forum.example.com/git-patches/42.patch | git am",
    )
  end

  it "links to the patch file and shows the command" do
    expect(described_class.new(url, label: "Download this patch").to_html).to eq(
      '<p class="git-patches-apply"><a href="https://forum.example.com/git-patches/42.patch" target="_blank" rel="noopener">' \
        "Download this patch</a>: <code>curl -fsSL https://forum.example.com/git-patches/42.patch" \
        " | git am</code></p>",
    )
  end

  it "escapes the URL for the shell and both for HTML" do
    note = described_class.new("https://forum.example.com/a b/1.patch?x=<y>", label: "<b>")
    expect(note.command).to eq(
      'curl -fsSL https://forum.example.com/a\ b/1.patch\?x\=\<y\> | git am',
    )
    expect(note.to_html).to include("&lt;b&gt;</a>").and include("x=&lt;y&gt;")
  end
end
