# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "../../../lib/git_patches/patch"
require_relative "../../../lib/git_patches/patch_file"
require_relative "../fixture_email"

RSpec.describe "A patch file through git am" do # rubocop:disable RSpec/DescribeClass
  def git(dir, *args, stdin: nil)
    env = {
      "GIT_CONFIG_GLOBAL" => File::NULL,
      "GIT_CONFIG_NOSYSTEM" => "1",
      "GIT_COMMITTER_NAME" => "Cy Reviewer",
      "GIT_COMMITTER_EMAIL" => "cy@example.com",
    }
    options = { stdin_data: stdin, binmode: true }
    output, status = Open3.capture2e(env, "git", "-C", dir, *args, **options)
    raise "git #{args.join(" ")} failed:\n#{output}" unless status.success?
    output
  end

  it "makes the commit the email carried, with its author, date, and message" do
    patch = FixtureEmail.patch(:other_author)

    Dir.mktmpdir do |dir|
      git(dir, "init", "-q")
      File.write(File.join(dir, "greeting.rb"), "def greeting(name)\n  \"Hello, \#{name}\"\nend\n")
      git(dir, "add", "greeting.rb")
      git(dir, "commit", "-q", "--author=Ada Example <ada@example.com>", "-m", "Greet by name")

      git(dir, "am", "-q", stdin: GitPatches::PatchFile.new(patch).to_s)

      expect(git(dir, "log", "-1", "--date=rfc", "--format=%an <%ae>%n%ad%n%B")).to eq(<<~COMMIT.b)
        Zoë Example <zoe@example.com>
        Fri, 6 Nov 2026 10:00:00 +0000
        Exclaim the greeting

        Signed-off-by: Zoë Example <zoe@example.com>

      COMMIT
      expect(File.read(File.join(dir, "greeting.rb"))).to include('"Hello, #{name}!"')
    end
  end
end
