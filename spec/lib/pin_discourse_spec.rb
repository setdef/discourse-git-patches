# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

RSpec.describe "bin/pin-discourse" do # rubocop:disable RSpec/DescribeClass
  let(:root) { File.expand_path("../..", __dir__) }
  let(:copied) { %w[bin/pin-discourse .config/discourse.yml] }
  let(:commit) { "0123456789abcdef0123456789abcdef01234567" }
  let(:image) { "docker.io/discourse/discourse_test@sha256:#{"ab" * 32}" }

  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      copied.each do |path|
        FileUtils.mkdir_p(File.dirname(File.join(folder, path)))
        FileUtils.cp(File.join(root, path), File.join(folder, path))
      end
      example.run
    end
  end

  let(:file) { File.join(@folder, ".config/discourse.yml") }

  def pin(*arguments)
    Open3.capture3(RbConfig.ruby, File.join(@folder, "bin/pin-discourse"), *arguments)
  end

  it "writes the commit and the image, and leaves the rest of the file" do
    comments = File.binread(file).lines.grep(/\A#/)
    output, complaint, status = pin(commit, image)
    expect([output, complaint, status.exitstatus]).to eq(["", "", 0])
    expect(File.binread(file).lines(chomp: true)).to eq(
      [*comments.map(&:chomp), "commit: #{commit}", "image: #{image}"],
    )
  end

  it "takes nothing but a full commit and an image by its digest" do
    before = File.binread(file)
    [
      [],
      [commit],
      ["", image],
      ["latest", image],
      ["#{commit}\nimage: other", image],
      [commit, "docker.io/discourse/discourse_test:release"],
      [commit, "docker.io/discourse/discourse_test@"],
    ].each do |arguments|
      _output, complaint, status = pin(*arguments)
      expect([complaint, status.exitstatus]).to eq(
        ["Usage: ruby bin/pin-discourse COMMIT NAME@sha256:DIGEST\n", 1],
      )
    end
    expect(File.binread(file)).to eq(before)
  end

  it "fails when the file has no line for one of them" do
    File.write(file, "commit: #{commit}\n")
    _output, complaint, status = pin(commit, image)
    expect([complaint, status.exitstatus]).to eq([".config/discourse.yml has no image\n", 1])
  end
end
