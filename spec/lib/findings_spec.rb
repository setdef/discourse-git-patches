# frozen_string_literal: true

require "stringio"
require_relative "../comparison/findings"

RSpec.describe Findings do
  let(:out) { StringIO.new }

  # Compares so many emails, of which the block says what became of each. Returns the
  # exit status.
  def compare(count, &outcome)
    findings = described_class.new(1..count, again: "compare 1 NUMBER", out: out)
    findings.gather { |number| [:polled, "email #{number}\n".b, outcome.(number)] }
  end

  def verdict = out.string.lines(chomp: true).grep(/\AVerdict/)

  def differs_at(*numbers) =
    ->(number) { numbers.include?(number) ? "offered, and DIFFERENT" : "offered, and the same" }

  it "says how many it compared, and exits 0 when none that is offered differs" do
    expect(compare(3, &differs_at)).to eq(0)
    expect(out.string).to include("     3 offered, and the same\n")
    expect(verdict).to eq(["Verdict after 3 of 3 emails: no offered patch differs from git am."])
    expect(out.string).not_to include("compare 1 NUMBER")
  end

  it "exits 1 for a disagreement, with each email that differs and how to compare one again" do
    expect(compare(4, &differs_at(2, 4))).to eq(1)
    expect(verdict).to eq(["Verdict after 4 of 4 emails: 2 differ from git am: 2 4"])
    expect(out.string).to include("== 2, polled\n", "email 4\n", "compare 1 NUMBER\n")
    expect(out.string).not_to include("email 1\n")
  end

  it "exits 2 with no disagreement when something else stops it, and says what" do
    stopped = compare(9) { |number| number < 3 ? "not a patch" : raise(ThreadError, "no\nmore") }
    expect(stopped).to eq(2)
    expect(verdict).to eq(
      [
        "Verdict after 2 of 9 emails: stopped by ThreadError: no more, " \
          "not by a disagreement. None differed so far.",
      ],
    )
  end

  it "exits 1 when something stops it after a disagreement, and says both" do
    stopped = compare(9) { |number| number < 3 ? differs_at(1).(number) : raise(IOError, "full") }
    expect(stopped).to eq(1)
    expect(verdict).to eq(
      ["Verdict after 2 of 9 emails: stopped by IOError: full, and 1 differs from git am: 1"],
    )
  end

  it "says how far it got when somebody stops it, and lets the signal end the process" do
    expect do
      compare(9) { |number| number < 2 ? "not a patch" : raise(SignalException, "TERM") }
    end.to raise_error(SignalException)
    expect(verdict).to eq(
      [
        "Verdict after 1 of 9 emails: stopped by SignalException: SIGTERM, " \
          "not by a disagreement. None differed so far.",
      ],
    )
  end

  it "exits 2 when Git fails on an email, which then was never compared" do
    stopped = compare(9) { |number| number < 3 ? "not a patch" : "not offered: git" }
    expect(stopped).to eq(2)
    expect(verdict).to eq(
      [
        "Verdict after 2 of 9 emails: stopped by Findings::GitFailed: on email 3, " \
          "not by a disagreement. None differed so far.",
      ],
    )
  end

  it "exits 2 when no email is offered and applied, as then nothing was compared" do
    expect(compare(2) { "not a patch" }).to eq(2)
    expect(verdict).to eq(
      ["Verdict after 2 of 2 emails: none is offered and applied, so nothing was compared."],
    )
  end

  it "lists no more emails in a verdict than an issue has room for" do
    compare(5_002) { "offered, and DIFFERENT" }
    expect(verdict.first).to end_with(" 4999 5000 and 2 more, which are above")
  end
end
