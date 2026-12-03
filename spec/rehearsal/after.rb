# frozen_string_literal: true

# Run by bin/rehearse-upgrade with this version, after spec/rehearsal/before.rb
# and the migrations: checks what becomes of the posts.

Jobs.run_immediately!

class Rehearsal
  WHOLE = %w[single sent_long_line sent_binary encoded tea].freeze

  # Discourse may have converted the emails of these.
  CONVERTED = %w[other_author fences markup sent_other_author latin1].freeze

  # How v0.1.0 and v0.1.1 started the note that they drew under a post, with its link.
  OLD_NOTE = '<p class="git-patches-apply">'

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

  def cooked_before(name) = post(name).custom_fields["rehearsal_cooked"]

  def unchanged?(name) = post(name).raw == raw_before(name) && patch_in(name).nil?

  # The text of the post, above the author line and the diff, before the upgrade.
  def message_before(name) = raw_before(name).partition(/\n+(?:<p>)?Author: /).first

  # The text that this version gives the post of a patch that arrives.
  def written(name)
    shortest = [SiteSetting.min_first_post_length, SiteSetting.min_post_length].max
    lengths = shortest..SiteSetting.max_post_length
    filler = I18n.t("git_patches.by_email")
    GitPatches::PostText.new(patch_in(name), lengths: lengths, filler: filler).to_s
  end

  # Each job of this plugin that Discourse runs once, in the order that Discourse
  # queues them.
  def upgrade
    jobs =
      Jobs::Onceoff.onceoff_job_klasses.select { |job| job.name.start_with?("Jobs::GitPatches") }
    jobs.each { |job| job.new.execute({}) }
  end

  def run
    check("the old setting's value is carried over", !SiteSetting.git_patches_serve_files)
    while_off
    once_on
    posted_whole
    left_alone
    old_notes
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
    [*WHOLE, "replied", "retyped"].each do |name|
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
    messages
  end

  # Discourse shows the message of a post that v0.1.0 made as Markdown, until it
  # has the text that this version writes. Text that someone has changed stays.
  def messages
    WHOLE.each do |name|
      check("#{name}: its text is this version's", post(name).raw == written(name), post(name).raw)
    end
    check(
      "retyped: the message as someone changed it is kept",
      post("retyped").raw == message_before("retyped"),
      post("retyped").raw,
    )
    check(
      "replied: the message is kept as it was",
      post("replied").raw.start_with?(message_before("replied")),
      post("replied").raw,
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

  def old_notes
    [*CONVERTED, "edited", "deleted"].each do |name|
      check("#{name}: the old version drew its note", cooked_before(name).include?(OLD_NOTE))
      check(
        "#{name}: its old note is gone",
        post(name).cooked.exclude?(OLD_NOTE),
        post(name).cooked,
      )
      version = post(name).custom_fields["rehearsal_version"].to_i
      check("#{name}: no edit is recorded", post(name).version == version)
    end
    saved = GitPatches::SavedPatch.fields.select(:post_id)
    noted = Post.with_deleted.where.not(id: saved).select { |post| post.cooked.include?(OLD_NOTE) }
    check("no post without a saved patch has a note", noted.empty?, noted.map(&:id))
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
