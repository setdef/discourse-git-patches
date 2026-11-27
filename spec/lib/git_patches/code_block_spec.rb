# frozen_string_literal: true

require_relative "../../../lib/git_patches/code_block"

RSpec.describe GitPatches::CodeBlock do
  it "fences content that has no backticks with three" do
    expect(described_class.new("+x\n", language: "diff").to_s).to eq("```diff\n+x\n```\n")
  end

  it "makes the fence one longer than the longest run of backticks inside" do
    block = described_class.new("+`````markdown\n+inline ``code``\n")
    expect(block.fence).to eq("``````")
  end

  it "ends content that has no final newline with one" do
    expect(described_class.new("+x").to_s).to eq("```\n+x\n```\n")
  end

  it "leaves tildes alone, since a backtick fence can't be closed by them" do
    expect(described_class.new("~~~~\n").fence).to eq("```")
  end
end
