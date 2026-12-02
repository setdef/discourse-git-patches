# frozen_string_literal: true

require "json"
require_relative "../../../lib/git_patches/kept_changes"

RSpec.describe GitPatches::KeptChanges do
  def kept(changes) = described_class.dump(changes)

  def back(changes) = described_class.load(JSON.parse(kept(changes).to_json))

  it "has text as it is" do
    ["---\n+a\n", "+Zoë 茶\r\n", "+  \e\n", ""].each do |text|
      expect(kept(text.b)).to eq("changes" => text)
      expect(back(text.b)).to eq(text.b)
    end
  end

  it "has in Base64 what isn't UTF-8, or has a NUL, which Postgres can't keep in text" do
    ["+caf\xE9\n", "+\0\n", (0..255).map(&:chr).join].each do |changes|
      expect(kept(changes.b)).to eq("changes_base64" => [changes].pack("m0"))
      expect(back(changes.b)).to eq(changes.b)
    end
  end

  it "takes no text for Base64, though it could be" do
    text = ["+caf\xE9\n"].pack("m0")
    expect(back(text.b)).to eq(text.b)
  end

  it "gives bytes, and changes nothing that it is given" do
    changes = "+é\n".b.freeze
    expect([back(changes).encoding, back("\xE9".b).encoding].uniq).to eq([Encoding::BINARY])
  end
end
