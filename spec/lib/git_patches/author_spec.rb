# frozen_string_literal: true

require_relative "../../../lib/git_patches/author"

RSpec.describe GitPatches::Author do
  def author(name, address = "ada@example.com") = described_class.new(name: name, address: address)

  it "has no name where Git gives the address as the name" do
    expect(described_class.of("Ada", "ada@example.com")).to eq(author("Ada")).and be_named
    expect(described_class.of("ada@example.com", "ada@example.com")).to eq(author(""))
    expect(author("")).not_to be_named
  end

  {
    "ada@example.com" => true,
    "ada" => true,
    "ada@example.com@example.com" => true,
    "a b@example.com," => true,
    "" => false,
    " " => false,
  }.each do |address, addressed|
    it "#{addressed ? "has" : "hasn't"} an address of #{address.inspect}" do
      expect(author("Ada", address).addressed?).to be(addressed)
    end
  end

  describe "#to_s" do
    it "writes a plain name before the address" do
      expect(author("Zoë Example").to_s).to eq("Zoë Example <ada@example.com>")
    end

    it "quotes a name with special characters" do
      expect(author('Ada "Q." Example').to_s).to eq('"Ada \"Q.\" Example" <ada@example.com>')
    end

    it "adds parentheses to a name that has them at both ends, which Git takes off, and to no other" do
      written = ["(Ada)", "Ada (Ink)", "(Ink) Ada"].map { |name| author(name).to_s }
      expect(written).to eq(
        [
          '"((Ada))" <ada@example.com>',
          '"Ada (Ink)" <ada@example.com>',
          '"(Ink) Ada" <ada@example.com>',
        ],
      )
    end

    it "writes only the address when there is no name" do
      expect(author("").to_s).to eq("ada@example.com")
    end

    it "writes an address with no at sign as Git reads one, in brackets and with nothing quoted" do
      expect(author("Ada, Jr.", "ada").to_s).to eq("Ada, Jr. <ada>")
      expect(author("", "ada").to_s).to eq("<ada>")
    end

    it "quotes an address that Git would read otherwise" do
      expect(author("Ada", 'a"(@example.com').to_s).to eq('Ada <"a\"(@example.com">')
    end
  end
end
