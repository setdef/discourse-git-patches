# frozen_string_literal: true

class CreateGitPatchesWaitingEmails < ActiveRecord::Migration[8.0]
  def change
    create_table :git_patches_waiting_emails do |t|
      t.integer :user_id, null: false, index: true
      t.integer :incoming_email_id, index: true
      t.binary :bytes, null: false
      t.string :encoding, null: false
      t.string :source
      t.datetime :sent_at, null: false
      t.datetime :try_at, null: false
      t.datetime :created_at, null: false
    end

    # When an admin anonymizes or deletes an account, Discourse deletes its records of the
    # account's emails. Those that wait go with them, also while the plugin is off.
    add_foreign_key :git_patches_waiting_emails, :incoming_emails, on_delete: :cascade
  end
end
