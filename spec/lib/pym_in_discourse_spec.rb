# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "rbconfig"
require "tmpdir"

RSpec.describe "bin/pym-in-discourse" do # rubocop:disable RSpec/DescribeClass
  script = File.expand_path("../../bin/pym-in-discourse", __dir__)

  def run(script, *arguments) = Open3.capture3(RbConfig.ruby, script, *arguments)

  it "says how to use it, and starts nothing, for --help" do
    output, complaint, status = run(script, "--help")
    expect([complaint, status.exitstatus]).to eq(["", 0])
    expect(output).to start_with("Usage: ruby bin/pym-in-discourse [--concurrency=N] [FILE...]\n")
    expect(output).to include("--concurrency=N")
  end

  it "takes from 1 to 15 runs at once, and starts nothing for another number" do
    %w[0 16].each do |number|
      output, complaint, status = run(script, "--concurrency=#{number}", "lib/git_patches/patch.rb")
      expect([output, complaint, status.exitstatus]).to eq(
        ["", "--concurrency takes a number from 1 to 15\n", 1],
      )
    end
  end

  it "names what isn't a file in lib or app, and starts nothing" do
    output, complaint, status = run(script, "lib/git_patches/patch.rb", "plugin.rb", "lib/none.rb")
    expect([output, complaint, status.exitstatus]).to eq(
      ["", "These aren't files in lib or app:\nplugin.rb\nlib/none.rb\n", 1],
    )
  end

  # In a copy of the plugin whose bin/in-discourse starts no container: it shows the end of
  # what it was given, and leaves the reports of a run, and its exit status.
  describe "with what pym reports" do
    around { |example| Dir.mktmpdir { |folder| (@folder = folder) && example.run } }

    let(:prefix) { "plugins/discourse-git-patches/" }

    before do
      add("bin/pym-in-discourse", File.read(script))
      add("lib/git_patches/patch.rb", "")
      add("app/jobs/redraw.rb", "")
    end

    define_method(:script) { script }

    def add(path, content)
      file = File.join(@folder, path)
      FileUtils.mkdir_p(File.dirname(file))
      File.write(file, content)
    end

    # reports: the statuses of each file's mutants, by the file's path, by the report's name.
    def run_with(*arguments, reports:, status: 0)
      contents =
        reports.transform_values do |files|
          mutants =
            files.transform_values { |all| { mutants: all.map { |each| { status: each } } } }
          JSON.generate(files: mutants)
        end
      add("bin/in-discourse", <<~RUBY)
        puts ARGV.drop(6)
        Dir.chdir(#{@folder.dump})
        Dir.mkdir("tmp")
        Dir.mkdir("tmp/mutation")
        #{contents}.each { |name, content| File.write("tmp/mutation/\#{name}.json", content) }
        exit #{status}
      RUBY
      run(File.join(@folder, "bin/pym-in-discourse"), *arguments)
    end

    it "passes when every file had a mutant that ran, and none survived" do
      output, complaint, status =
        run_with(
          reports: {
            "config.kdl" => {
              "lib/git_patches/patch.rb" => %w[Killed Ignored],
            },
            "discourse.kdl" => {
              "#{prefix}app/jobs/redraw.rb" => %w[Timeout],
            },
          },
        )
      expect([complaint, status.exitstatus]).to eq(["", 0])
      expect(output.lines(chomp: true)).to eq(
        [
          "",
          "copy",
          ".config/pym/config.kdl",
          "lib/git_patches/patch.rb",
          ".",
          "#{prefix}.config/pym/discourse.kdl",
          "#{prefix}app/jobs/redraw.rb",
        ],
      )
    end

    it "runs only the files that it's given, as many mutants at once as it's told" do
      output, _complaint, status =
        run_with(
          "--concurrency=3",
          "lib/git_patches/patch.rb",
          reports: {
            "config.kdl" => {
              "lib/git_patches/patch.rb" => %w[Killed],
            },
          },
        )
      expect(status.exitstatus).to eq(0)
      expect(output.lines(chomp: true)).to eq(
        %w[3 copy .config/pym/config.kdl lib/git_patches/patch.rb],
      )
    end

    it "fails when a mutant survived, and says how to run it again" do
      _output, complaint, status =
        run_with(
          reports: {
            "config.kdl" => {
              "lib/git_patches/patch.rb" => %w[Killed Survived],
            },
            "discourse.kdl" => {
              "#{prefix}app/jobs/redraw.rb" => %w[Killed NoCoverage],
            },
          },
          status: 1,
        )
      expect(status.exitstatus).to eq(1)
      expect(complaint).to eq(<<~TEXT)
        Run the mutants of the files where one survived again with:
        ruby bin/pym-in-discourse lib/git_patches/patch.rb app/jobs/redraw.rb
      TEXT
    end

    it "fails when a file had no mutant that ran, though pym passed" do
      _output, complaint, status =
        run_with(
          reports: {
            "config.kdl" => {
              "lib/git_patches/patch.rb" => %w[Ignored RuntimeError],
            },
          },
        )
      expect(status.exitstatus).to eq(1)
      expect(complaint).to eq(<<~TEXT)
        These files had no mutant that ran:
        lib/git_patches/patch.rb
        app/jobs/redraw.rb
      TEXT
    end

    it "fails when pym fails, though every file had a mutant that ran" do
      _output, _complaint, status =
        run_with(
          "lib/git_patches/patch.rb",
          reports: {
            "config.kdl" => {
              "lib/git_patches/patch.rb" => %w[Killed],
            },
          },
          status: 2,
        )
      expect(status.exitstatus).to eq(1)
    end
  end
end
