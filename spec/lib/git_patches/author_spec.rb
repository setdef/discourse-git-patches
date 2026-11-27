# frozen_string_literal: true

require_relative "../../../lib/git_patches/author"

RSpec.describe GitPatches::Author do
  describe ".parse" do
    it "reads a name and an address in angle brackets" do
      expect(described_class.parse("Ada Example <ada@example.com>")).to eq(
        described_class.new(name: "Ada Example", address: "ada@example.com"),
      )
    end

    it "unquotes a quoted name" do
      author = described_class.parse('"Example, Ada \"Q\"" <ada@example.com>')
      expect(author.name).to eq('Example, Ada "Q"')
    end

    it "reads a name given as a comment after the address" do
      expect(described_class.parse("ada@example.com (Ada Example)").name).to eq("Ada Example")
    end

    it "reads a bare address as an author with no name" do
      author = described_class.parse("ada@example.com")
      expect([author.name, author.address, author.named?]).to eq(["", "ada@example.com", false])
    end

    it "reads a missing header as an author with no name and no address" do
      expect(described_class.parse(nil)).to eq(described_class.new(name: "", address: ""))
    end
  end

  describe "#to_s" do
    it "writes a plain name before the address" do
      author = described_class.new(name: "Zoë Example", address: "zoe@example.com")
      expect(author.to_s).to eq("Zoë Example <zoe@example.com>")
    end

    it "quotes a name with special characters" do
      author = described_class.new(name: 'Ada "Q." Example', address: "ada@example.com")
      expect(author.to_s).to eq('"Ada \"Q.\" Example" <ada@example.com>')
    end

    it "writes only the address when there is no name" do
      expect(described_class.new(name: "", address: "ada@example.com").to_s).to eq(
        "ada@example.com",
      )
    end
  end
end
