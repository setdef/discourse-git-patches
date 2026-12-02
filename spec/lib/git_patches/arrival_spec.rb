# frozen_string_literal: true

require_relative "../../../lib/git_patches/arrival"

RSpec.describe GitPatches::Arrival do
  def sent(bytes, **options) = described_class.new(bytes: bytes, **options).sent

  let(:ambiguous) { "Subject: Zoë\n\ncafé\n" }
  let(:latin) { "Subject: Zo\xEB\n\ncaf\xE9\n".b }

  it "doesn't know the bytes that were sent, when nothing says that they weren't converted" do
    [nil, :unknown, :group_smtp, :pop3_poll, :handle_mail].each do |source|
      expect(sent(ambiguous, source: source)).to be_nil
    end
  end

  it "has the bytes of what Discourse makes of no email" do
    ["Subject: Zoe\n\n", "Subject: Zoë 茶\n\n", "Subject: Zo\xEB\n\n"].each do |bytes|
      expect(sent(bytes)).to eq(bytes)
    end
  end

  describe "over POP3" do
    it "has the bytes of a mail server" do
      expect(sent(ambiguous.b, source: :pop3_poll)).to eq(ambiguous.b)
    end

    it "is known by its source, and not by its bytes alone" do
      expect(sent(ambiguous.b)).to be_nil
      expect(sent(ambiguous.b, source: :handle_mail)).to be_nil
    end
  end
end
