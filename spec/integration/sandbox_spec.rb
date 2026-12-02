# frozen_string_literal: true

require_relative "../lib/git_program_examples"

# Needs a system that has Landlock, as Linux has since 5.13.
RSpec.describe GitPatches::Sandbox do
  it "is what runs Git" do
    expect(GitPatches::GitProgram.runner).to be_a(described_class)
  end

  it_behaves_like "a runner of Git's programs" do
    let(:runner) { described_class.new }
  end

  describe "what a program can reach" do
    around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

    def run_ruby(code)
      bin = File.join(@folder, "bin")
      inside = File.join(@folder, "inside")
      [bin, inside].each { |folder| Dir.mkdir(folder) }
      File.write(File.join(bin, "git"), "#!#{RbConfig.ruby} --disable=gems\n#{code}\n", perm: 0o755)
      input = File.join(@folder, "input")
      File.write(input, "")
      program =
        GitPatches::GitProgram.new(path: "#{bin}:#{ENV["PATH"]}", runner: described_class.new)
      program.run("x", folder: inside, input: input)
    end

    it "is its folder, and no other file" do
      expect(run_ruby("File.write('a', 'b'); print File.read('a')")).to eq("b")
    end

    {
      "the forum's files" => "File.read('#{Rails.root.join("config/application.rb")}')",
      "a file beside its folder" => "File.write('../a', 'b')",
      "the network" => "require 'socket'; TCPSocket.new('127.0.0.1', 6379)",
      "another program" => "spawn('true')",
      "more memory than it needs" => "'a' * 2_000_000_000",
    }.each do |what, code|
      it "isn't #{what}" do
        expect { run_ruby(code) }.to raise_error(
          GitPatches::GitProgram::Refused,
          /Err|EPERM|EACC|Memory/,
        )
      end
    end
  end
end
