# frozen_string_literal: true

# Run by bin/rehearse-upgrade with this version, after spec/rehearsal/before.rb
# and the migrations: checks what becomes of the posts.

Jobs.run_immediately!

class Rehearsal
  WHOLE = %w[single sent_long_line sent_binary encoded tea].freeze

  # Discourse may have converted the emails of these.
  CONVERTED = %w[other_author fences markup sent_other_author latin1].freeze

  def initialize
    @failures = 0
  end

  def check(what, passed, detail = nil)
    puts "#{passed ? "ok  " : "FAIL"} #{what}"
    return if passed
    puts "     #{detail.inspect}" if detail
    @failures += 1
  end

  def post(name)
    id = PostCustomField.find_by(name: "rehearsal", value: name).post_id
    Post.with_deleted.find(id)
  end

  def patch_in(name) = GitPatches::SavedPatch.of(post(name))

  def sent(name) = GitPatches::MailReader.patch(post(name).raw_email)

  def diffs(name)
    Nokogiri::HTML5.fragment(post(name).cooked).css("code.lang-diff").map(&:text)
  end

  def raw_before(name) = post(name).custom_fields["rehearsal_raw"]

  def unchanged?(name) = post(name).raw == raw_before(name) && patch_in(name).nil?

  def upgrade = Jobs::GitPatchesSavePostedDiffs.new.execute({})

  def run
    check("the old setting's value is carried over", !SiteSetting.git_patches_serve_files)
    while_off
    once_on
    posted_whole
    left_alone
    earlier
    @failures
  end

  def while_off
    SiteSetting.git_patches_enabled = false
    upgrade
    check(
      "nothing changes while the plugin is off",
      [*WHOLE, *CONVERTED].all? { |name| unchanged?(name) },
    )
  end

  def once_on
    SiteSetting.git_patches_enabled = true
    SiteSetting.git_patches_serve_files = true
    upgrade
  end

  def posted_whole
    [*WHOLE, "replied"].each do |name|
      check("#{name}: its patch is saved as it was sent", patch_in(name) == sent(name))
      check(
        "#{name}: its diff is out of its text",
        post(name).raw.exclude?("diff --git"),
        post(name).raw,
      )
      check("#{name}: its text is kept", post(name).raw.present?)
      check("#{name}: one diff is shown", diffs(name) == [sent(name)&.shown_diff], diffs(name).size)
      version = post(name).custom_fields["rehearsal_version"].to_i
      check("#{name}: no edit is recorded", post(name).version == version)
    end
    check(
      "replied: text added to the post is kept",
      post("replied").raw.include?("Applied, thank you."),
    )
  end

  def left_alone
    [*CONVERTED, "edited", "trimmed", "reply"].each do |name|
      check("#{name}: it is left alone", unchanged?(name))
    end
    CONVERTED.each do |name|
      check("#{name}: its text has its diff", post(name).raw.include?("diff --git"))
    end
    check("deleted: it is left alone", patch_in("deleted").nil?)
  end

  # What rake git_patches:save does with SAVE=1.
  def earlier
    backfill = GitPatches::Backfill.new
    found = []
    left = {}
    leave = ->(post, problem) { left[post.custom_fields["rehearsal"]] = problem }
    backfill.each(left: leave) { |post, _patch| found << post.custom_fields["rehearsal"] }
    check("the task finds the edited and the trimmed post", found.sort == %w[edited trimmed], found)
    converted = CONVERTED.index_with(:converted)
    check("the task lists the posts whose emails may have been converted", left == converted, left)
    backfill.each { |post, patch| backfill.save(post, patch) }
    CONVERTED.each { |name| check("#{name}: it is left alone again", unchanged?(name)) }
    check("trimmed: its diff is shown", diffs("trimmed") == [sent("trimmed").shown_diff])
    check("edited: its text is kept", post("edited").raw == raw_before("edited"))
  end
end

failures = Rehearsal.new.run
puts(failures.zero? ? "The rehearsal passed." : "The rehearsal failed #{failures} checks.")
exit(1) if failures.positive?
