# frozen_string_literal: true

require_relative "../../../lib/git_patches/delivered_emails"
require_relative "../memory_redis"

RSpec.describe GitPatches::DeliveredEmails do
  let(:redis) { MemoryRedis.new }
  let(:emails) { described_class.new(redis) }

  # One text that Discourse makes of two emails.
  let(:text) { "Zoë\n" }
  let(:latin) { "Zo\xEB\n".b }

  it "has the bytes of an email that was UTF-8, whichever encoding Ruby has them in" do
    emails.add(text.b)
    expect(described_class.new(redis).bytes_of(text)).to eq(text)
    expect(emails.bytes_of(text.b)).to eq(text.b)
  end

  it "has the bytes of an email that Discourse converted" do
    emails.add(latin)
    expect(emails.bytes_of(text)).to eq(latin)
  end

  it "has none of an email that it doesn't know" do
    emails.add(text)
    emails.add(latin)
    expect(emails.bytes_of("Zoë")).to be_nil
    expect(emails.bytes_of(latin)).to be_nil
  end

  it "has none of two emails that Discourse makes the same text of, in either order" do
    [[text, latin], [latin, text], [latin, text, text], [text, latin, latin]].each do |added|
      emails = described_class.new(MemoryRedis.new)
      added.each { |bytes| emails.add(bytes) }
      expect(emails.bytes_of(text)).to be_nil
    end
  end

  it "has the bytes of an email that was delivered again" do
    2.times { emails.add(latin) }
    expect(emails.bytes_of(text)).to eq(latin)
  end

  it "keeps nothing of an email that Discourse can't have made of another" do
    ["Zoe\n", "茶\n"].each { |email| emails.add(email) }
    expect(redis.sets).to be_empty
  end

  it "keeps the same size of each email, whatever its length, and nothing that it says" do
    ["é", "\xE9 converted", "é" * 100_000].each { |email| emails.add(email) }
    expect(redis.sets.keys).to eq(["git_patches_delivered_emails"])
    expect(redis.sets.values.first.keys).to all(match(/\A\h{64} (?:unchanged|converted)\z/))
  end

  it "keeps the last of them, up to a limit" do
    emails = described_class.new(redis, limit: 2)
    %w[à é ï].each { |email| emails.add(email) }
    expect(%w[à é ï].map { |email| emails.bytes_of(email) }).to eq([nil, "é", "ï"])
    expect(redis.sets.values.map(&:size)).to eq([2])
  end

  it "forgets two emails with one text at once, wherever the limit is" do
    (3..6).each do |limit|
      emails = described_class.new(MemoryRedis.new, limit: limit)
      [text, "à", "é", latin].each { |email| emails.add(email) }
      answers =
        %w[ï ö ü ñ].map do |email|
          emails.add(email)
          emails.bytes_of(text)
        end
      expect(answers).to all(be_nil)
    end
  end

  it "says that it failed, when it can't look" do
    allow(redis).to receive(:zrank).and_raise(IOError, "closed")
    expect { emails.bytes_of("Zoë") }.to raise_error(described_class::Failed, "closed")
  end

  it "keeps each for three days, and all of them for three days after the last" do
    now = Time.at(1_800_000_000)
    allow(Time).to receive(:now) { now }
    emails.add("é")
    now += 3 * 24 * 60 * 60 - 1
    emails.add("ï")
    expect(emails.bytes_of("é")).to eq("é")
    now += 1
    emails.add("ö")
    expect(%w[é ï].map { |email| emails.bytes_of(email) }).to eq([nil, "ï"])
    expect(redis.seconds.values).to eq([3 * 24 * 60 * 60])
  end
end
