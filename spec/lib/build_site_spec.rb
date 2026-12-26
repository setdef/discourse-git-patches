# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"
require_relative "repository_files"

RSpec.describe "bin/build-site" do # rubocop:disable RSpec/DescribeClass
  root = RepositoryFiles::ROOT
  settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))

  # A copy of the script and its settings, so that a build of the repository's site, which
  # may be going on, keeps the copy of the settings that it reads.
  around do |example|
    Dir.mktmpdir do |folder|
      %w[bin/build-site .config/rdoculous/config.kdl].each do |path|
        FileUtils.mkdir_p(File.join(folder, File.dirname(path)))
        FileUtils.cp(File.join(root, path), File.join(folder, path))
      end
      @script = File.join(folder, "bin/build-site")
      example.run
    end
  end

  # Stands in for RDoculous: prints what it is told to do, and the settings it is given.
  def rdoculous(status = 0)
    code = "puts ARGV.join(' '), File.read(ARGV[2]); exit #{status}"
    [RbConfig.ruby, "-e", code, "--"]
  end

  it "has RDoculous build trunk's pages beside the published ones" do
    output, _complaint, status = Open3.capture3(RbConfig.ruby, @script, *rdoculous)
    expect(output).to start_with("build --config tmp/site-settings.kdl --output tmp/site\n")
    checked = settings.sub(/^versions "latest"$/, 'versions "latest-and-trunk"')
    expect(output.lines.drop(1).join).to eq(checked)
    expect(output).to include(%(\nversions "latest-and-trunk"\n))
    expect(status.exitstatus).to eq(0)
  end

  it "fails when the build fails" do
    _output, _complaint, status = Open3.capture3(RbConfig.ruby, @script, *rdoculous(1))
    expect(status.exitstatus).to eq(1)
  end

  it "says what to install when it can't start RDoculous" do
    _output, complaint, status = Open3.capture3(RbConfig.ruby, @script, "no-such-program")
    expect(complaint).to include("no-such-program didn't start. Install mise")
    expect(status.exitstatus).to eq(1)
  end

  it "has search engines list the address that the README links to" do
    main = "https://dgpatches.setdef.com/docs/"
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    expect(settings).to include(%(\ncanonical-root "#{main}"\n))
    expect(File.read(File.join(root, "README.md"))).to include("](#{main})")
  end

  it "lists in each audience's section the pages that the README lists for it" do
    readme = File.read(File.join(root, "README.md"))
    ["For people who send, read, or apply patches", "For admins"].each do |audience|
      listed = readme[/^#{audience}:\n\n((?:- .*\n)+)/, 1].scan(%r{\]\(docs/([\w-]+)\.md\)}).flatten
      section = settings[/^section "#{audience}" path="docs\/\{([^}]+)\}\.md"/, 1].split(",")
      expect(section).to match_array(listed)
    end
  end
end
