# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "../../../lib/git_patches/patch"
require_relative "../quick_git"

RSpec.describe GitPatches::Attachment do
  ENVIRONMENT = { "GIT_CONFIG_GLOBAL" => File::NULL, "GIT_CONFIG_NOSYSTEM" => "1" }.freeze

  # What an email can have between the changes to two files: the bytes of an attached
  # file, a line of bytes that are no text, and a signature.
  BETWEEN = [
    "\x89PNG\0\0\n",
    "\0\n",
    "\xFF\xD8\0x\n \0\n",
    "Z\0\r\n",
    "\0",
    " \0\n",
    "+\0\n",
    "\n",
    "-- \n2.54\n",
    "x\r\n",
    "\r",
  ].freeze

  around do |example|
    Dir.mktmpdir do |folder|
      (@folder = folder) && File.write(File.join(folder, "old"), "one\n")
      example.run
    end
  end

  def added(name) =
    "diff --git a/#{name} b/#{name}\nnew file mode 100644\n--- /dev/null\n+++ b/#{name}\n@@ -0,0 +1 @@\n+x\n"

  def without_header(name) = "--- /dev/null\n+++ b/#{name}\n@@ -0,0 +1 @@\n+x\n"

  def mode_changed = "diff --git a/old b/old\nold mode 100644\nnew mode 100755\n"

  def renamed =
    "diff --git a/old b/moved\nsimilarity index 100%\nrename from old\nrename to moved\n"

  def binary =
    "diff --git a/blob b/blob\nnew file mode 100644\nindex 0000000..1111111\nGIT binary patch\n" \
      "literal 1\nIcmZPo000310RR91\n\nliteral 0\nHcmV?d00001\n\n"

  # The changes that an email could have, in bytes, and the names of files to change.
  def random_changes(random, number)
    diffs = [->(name) { added(name) }, ->(name) { without_header(name) }]
    diffs += [->(_) { mode_changed }, ->(_) { renamed }, ->(_) { binary }]
    changes = +"---\n a | 1 +\n\n".b
    random
      .rand(1..4)
      .times do |index|
        changes << diffs.sample(random: random).call("f#{number}_#{index}").b
        changes << BETWEEN.sample(random: random).b if random.rand < 0.6
      end
    changes
  end

  # The files that git apply changes, or nil where it can't apply the diff.
  def touched(diff)
    File.binwrite(File.join(@folder, "patch"), diff)
    git = %w[git apply --numstat -z patch]
    output, status = Open3.capture2(ENVIRONMENT, *git, chdir: @folder, err: File::NULL)
    return unless status.success?
    fields = output.split("\0")
    names = []
    # A rename has no name in its count, and the old and the new name after it.
    until fields.empty?
      name = fields.shift.split("\t", 3).last
      names.concat(name.empty? ? fields.shift(2) : [name])
    end
    names
  end

  it "has in the shown diff every file that git apply changes, whatever bytes are between them" do
    random = Random.new(3)
    hidden = []
    applied = 0
    400.times do |number|
      changes = random_changes(random, number)
      names = touched(changes.delete_prefix("---\n".b)) or next
      applied += names.size
      diff = GitPatches::Patch.unread("").with(changes: changes).shown_diff
      hidden.push(*names.reject { |name| diff.include?(name) })
    end
    expect(applied).to be > 500
    expect(hidden).to be_empty
  end
end
