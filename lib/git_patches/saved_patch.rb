# frozen_string_literal: true

require_relative "kept_changes"

module GitPatches
  # The patch that arrived with a post, which Discourse keeps apart from the
  # post's text, as an attachment is. Nothing edits it. It goes where the post
  # goes, and outlasts the email it came in.
  module SavedPatch
    FIELD = "git_patch"

    # The most bytes of a patch to keep. Discourse keeps 10,000,000 in a custom
    # field, and author_id takes a few.
    LIMIT = 9_999_900

    # What Discourse keeps of the patch.
    # author_id: the ID of the account whose address the author's is, if one sent it.
    def self.dump(patch, author_id: nil)
      values = patch.to_h.except(:author, :changes).transform_keys(&:to_s)
      author = { "name" => patch.author.name, "address" => patch.author.address }
      values.merge(KeptChanges.dump(patch.changes), author, "author_id" => author_id)
    end

    # What Discourse keeps of an EmailedPatch: the patch, or the reason that it
    # isn't offered, and nothing of it.
    def self.dump_emailed(emailed, author_id:)
      problem = problem_with(emailed)
      problem ? { "problem" => problem.to_s } : dump(emailed.patch, author_id: author_id)
    end

    # Returns the reason that the patch of an EmailedPatch isn't offered, or nil.
    def self.problem_with(emailed)
      emailed.problem || (:size if dump(emailed.patch).to_json.bytesize > LIMIT)
    end

    # Returns the reason that the post's patch isn't offered, or nil.
    def self.problem_of(post) = (post.custom_fields[FIELD] || {})["problem"]

    # Returns the post's Patch, or nil, as when its author has deleted the post.
    def self.of(post)
      values = post.custom_fields[FIELD]
      return if values.blank? || values.key?("problem") || post.user_deleted
      author = Author.new(name: values["name"], address: values["address"])
      text = Patch.members.without(:author, :changes).index_with { |name| values[name.to_s] }
      Patch.new(author: author, changes: KeptChanges.load(values), **text)
    end

    # Returns what tells the post's patch from another with the same message: its changes, or
    # the reason that it isn't offered. Returns nil when the post has neither.
    def self.contents_of(post)
      values = post.custom_fields[FIELD]
      (values["problem"] || KeptChanges.load(values)) if values.present?
    end

    # What Discourse keeps of patches, and of the reasons that they aren't offered.
    def self.fields = PostCustomField.where(name: FIELD)

    # What Discourse keeps of the patches that aren't offered for this reason.
    def self.fields_with_problem(problem) =
      fields.where("value::json->>'problem' = ?", problem.to_s)

    # Yields each post that has a saved patch, but for deleted ones.
    def self.each_post(&block)
      Post.where(id: fields.select(:post_id)).find_each(&block)
    end

    # Puts the name and address that Discourse has given an anonymized account in
    # place of the author's, in every patch that the account sent as its author.
    def self.anonymize(user)
      anonymous = { "name" => user.username, "address" => user.email }
      each_by(user) do |post|
        post.custom_fields[FIELD] = post.custom_fields[FIELD].merge(anonymous)
        post.save_custom_fields
        post.rebake!
      end
    end

    def self.each_by(user, &block)
      ids = fields.where("value::json->>'author_id' = ?", user.id.to_s).pluck(:post_id)
      Post.with_deleted.where(id: ids).find_each(&block)
    end
    private_class_method :each_by
  end
end
