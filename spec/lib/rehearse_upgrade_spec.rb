# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require_relative "git_clone"
require_relative "repository_files"

RSpec.describe "bin/rehearse-upgrade" do # rubocop:disable RSpec/DescribeClass
  around do |example|
    Dir.mktmpdir do |folder|
      @project = folder
      example.run
    end
  end

  # A release branch has the tags of releases newer than its own, and may run on a
  # Discourse that is too old for them.
  it "rehearses an upgrade from each release that is no newer than this version" do
    FileUtils.mkdir(File.join(@project, "bin"))
    FileUtils.cp(File.join(RepositoryFiles::ROOT, "bin/rehearse-upgrade"), "#{@project}/bin")
    File.write(File.join(@project, "bin/in-discourse"), "")
    File.write(File.join(@project, "plugin.rb"), "# version: 1.0.1\n")
    clone = GitClone.new(@project)
    clone.git("add", "-A")
    clone.git("commit", "-q", "-m", "Release")
    %w[v0.3.0 v1.0.0 v1.0.1 v1.1.0 v10.0.0].each { |tag| clone.git("tag", tag) }

    script = File.join(@project, "bin/rehearse-upgrade")
    output, complaint, status = Open3.capture3(RbConfig.ruby, script)

    expect(status.exitstatus).to eq(0), complaint
    expect(output).to eq("== From v0.3.0\n== From v1.0.0\n== From v1.0.1\n")
  end
end
