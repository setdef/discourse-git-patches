# frozen_string_literal: true

require_relative "../../../lib/git_patches/conversion"

RSpec.describe GitPatches::Conversion do
  def possible?(bytes) = described_class.possible?(bytes)

  # What Discourse makes of bytes that aren't UTF-8.
  def made_of(bytes, charset) = bytes.dup.force_encoding(charset).encode("UTF-8")

  it "can have made whatever Discourse makes of bytes that aren't UTF-8" do
    ["caf\xE9", "\xC3\xC1\xCA", "Zo\xC3\xAB \xE9", "\x97", "\xFF"].each do |bytes|
      %w[ISO-8859-1 Windows-1252].each do |charset|
        expect(possible?(made_of(bytes, charset))).to be(true)
      end
    end
    latin = (0x80..0xFF).map { |byte| possible?(made_of("#{byte.chr}a", "ISO-8859-1")) }
    expect(latin).to all(be(true))
  end

  it "can have made what somebody wrote in UTF-8, if every letter is in one of two charsets" do
    expect(%w[Zoë café — € ¼].map { |text| possible?("#{text}\n") }).to all(be(true))
  end

  it "can't have made ASCII" do
    expect(possible?("plain\n")).to be(false)
    expect(possible?("")).to be(false)
  end

  it "can't have made letters of other charsets" do
    expect(%w[你 ż Zoë你 ☕].map { |text| possible?(text) }).to all(be(false))
    expect(possible?("\u0081—")).to be(false)
  end

  it "can't have made letters of what were UTF-8 bytes, which Discourse leaves as they are" do
    expect(possible?("Ã©\n")).to be(false)
  end

  it "can't have made bytes that aren't UTF-8" do
    expect(possible?("caf\xE9")).to be(false)
    expect(possible?("caf\xE9".b)).to be(false)
  end

  it "doesn't go by the encoding that Ruby has the bytes in, and leaves it as it is" do
    text = "Zoë".b.freeze
    expect(possible?(text)).to be(true)
    expect(text.encoding).to eq(Encoding::BINARY)
  end
end
