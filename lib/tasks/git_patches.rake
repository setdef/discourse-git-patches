# frozen_string_literal: true

desc "Save the patches of emails posted before the plugin saved them: lists them, and the posts that it leaves as they are, and saves the patches with SAVE=1"
task "git_patches:save" => :environment do
  unless SiteSetting.git_patches_enabled
    abort "Turn on git_patches_enabled first, to show what this saves."
  end

  backfill = GitPatches::Backfill.new
  save = ENV["SAVE"] == "1"
  count = left = 0

  leave =
    lambda do |post, problem|
      left += 1
      reason = I18n.t("git_patches.problems.#{problem}")
      puts "#{post.full_url} is left as it is, because of its email: #{reason}"
    end

  backfill.each(left: leave) do |post, patch|
    count += 1
    puts "#{post.full_url} #{patch.summary}"
    backfill.save(post, patch) if save
  end

  puts "Posts left as they are: #{left}"
  if save
    puts "Patches saved: #{count}"
  else
    puts <<~TEXT
      #{count} of the posts above would each show the diff of the email they were made from.
      Anyone who can see a post could open its patch file, which has the author's
      email address, while git_patches_serve_files is on.
      To save them, back up the forum, and run this again with SAVE=1.
    TEXT
  end
end
