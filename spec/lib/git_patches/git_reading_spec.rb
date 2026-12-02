# frozen_string_literal: true

require_relative "../../../lib/git_patches/git_reading"

RSpec.describe GitPatches::GitReading do
  def reading(info: "Author: Ada\nEmail: ada@example.com\nSubject: Greet\nDate: today\n\n", **files)
    described_class.of(info: info, message: "Why\n", changes: "---\n", **files)
  end

  it "has the values that git mailinfo prints, as it prints them" do
    expect(reading).to have_attributes(
      name: "Ada",
      address: "ada@example.com",
      subject: "Greet",
      date: "today",
      message: "Why\n",
      changes: "---\n",
    )
    spaced = reading(info: "Author: \fAda: \nEmail: \nSubject: Greet\r\nDate:  \n\n")
    expect([spaced.name, spaced.address, spaced.subject, spaced.date]).to eq(
      ["\fAda: ", "", "Greet\r", " "],
    )
  end

  it "has an empty value for one that git mailinfo doesn't print" do
    bare = reading(info: "\n")
    expect([bare.name, bare.address, bare.subject, bare.date]).to eq(["", "", "", ""])
  end

  it "has every line of a subject that git mailinfo prints as several" do
    expect(reading(info: "Subject: One\nSubject: \nSubject:  two\n\n").subject).to eq("One\n\n two")
  end

  # git am adds it.
  it "has a line break at the end of a message that has none, and none in an empty one" do
    expect([reading(message: "Why"), reading].map(&:message)).to eq(["Why\n", "Why\n"])
    expect(reading(message: "").message).to eq("")
  end

  it "is the same as another of the same values, whatever their encoding" do
    expect(reading(changes: "é".b)).to eq(reading(changes: "é"))
    expect(reading(changes: "é")).not_to eq(reading(changes: "e"))
  end

  it "has the changes in bytes, and the rest in UTF-8" do
    changed = reading(changes: "é\0\xE9")
    expect(changed.changes).to eq("é\0\xE9".b)
    expect(changed.message.encoding).to eq(Encoding::UTF_8)
  end

  it "says whether all of it that isn't changes is UTF-8" do
    expect(reading(message: "é".b, changes: "\xE9")).to be_text
    [{ message: "\xE9" }, { info: "Author: \xE9\n" }].each do |values|
      expect(reading(**values)).not_to be_text
    end
  end
end
