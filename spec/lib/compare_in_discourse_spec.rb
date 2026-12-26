# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

# In a folder whose bin/in-discourse starts no container: it prints what it was given.
RSpec.describe "bin/compare-in-discourse" do # rubocop:disable RSpec/DescribeClass
  around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

  before do
    FileUtils.mkdir(File.join(@folder, "bin"))
    FileUtils.cp(File.expand_path("../../bin/compare-in-discourse", __dir__), bin("."))
    File.write(bin("in-discourse"), "puts ARGV\nexit 3\n")
  end

  def bin(name) = File.join(@folder, "bin", name)

  def run(*arguments) = Open3.capture2(RbConfig.ruby, bin("compare-in-discourse"), *arguments)

  let(:comparison) { %w[bundle exec ruby plugins/discourse-git-patches/bin/compare-with-git-am] }

  it "compares 12,000 emails in Discourse, and exits as the comparison does" do
    output, status = run
    expect(output.split("\n")).to eq([*comparison, "12000"])
    expect(status.exitstatus).to eq(3)
  end

  it "compares only those asked for, so that one email can be compared again" do
    output, = run("1", "4711")
    expect(output.split("\n")).to eq([*comparison, "1", "4711"])
  end
end
