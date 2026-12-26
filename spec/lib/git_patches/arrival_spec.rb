# frozen_string_literal: true

require_relative "../../../lib/git_patches/arrival"
require_relative "../../../lib/git_patches/delivered_emails"
require_relative "../memory_redis"

RSpec.describe GitPatches::Arrival do
  def sent(bytes, **options) = described_class.new(bytes: bytes, **options).sent

  let(:ambiguous) { "Subject: Zoë\n\ncafé\n" }
  let(:latin) { "Subject: Zo\xEB\n\ncaf\xE9\n".b }
  let(:delivered) { GitPatches::DeliveredEmails.new(MemoryRedis.new) }

  it "doesn't know the bytes that were sent, when nothing says that they weren't converted" do
    [nil, :unknown, :group_smtp, :pop3_poll, :handle_mail].each do |source|
      expect(sent(ambiguous, source: source, delivered: delivered)).to be_nil
    end
  end

  it "has the bytes of what Discourse makes of no email" do
    ["Subject: Zoe\n\n", "Subject: Zoë 茶\n\n", "Subject: Zo\xEB\n\n"].each do |bytes|
      expect(sent(bytes)).to eq(bytes)
    end
  end

  it "has no source and no DeliveredEmails, unless it's given them" do
    expect(described_class.new(bytes: latin)).to have_attributes(source: nil, delivered: nil)
  end

  describe "over POP3" do
    it "has the bytes of a mail server" do
      expect(sent(ambiguous.b, source: :pop3_poll)).to eq(ambiguous.b)
    end

    it "is known by its source, and not by its bytes alone" do
      expect(sent(ambiguous.b)).to be_nil
      expect(sent(ambiguous.b, source: :handle_mail, delivered: delivered)).to be_nil
    end
  end

  describe "by direct delivery" do
    it "has the bytes that were delivered" do
      delivered.add(ambiguous)
      expect(sent(ambiguous, source: :handle_mail, delivered: delivered)).to eq(ambiguous)
      expect(sent("#{ambiguous}.", source: :handle_mail, delivered: delivered)).to be_nil
    end

    it "has the bytes that were delivered, before Discourse converted them" do
      delivered.add(latin)
      expect(sent(ambiguous, source: :handle_mail, delivered: delivered)).to eq(latin)
    end

    it "is known by its source as well" do
      delivered.add(ambiguous)
      [nil, :pop3_poll].each do |source|
        expect(sent(ambiguous, source: source, delivered: delivered)).to be_nil
      end
    end

    it "asks nothing of an email that Discourse can't have converted" do
      expect(sent("Zoe", source: :handle_mail, delivered: nil)).to eq("Zoe")
    end
  end
end
