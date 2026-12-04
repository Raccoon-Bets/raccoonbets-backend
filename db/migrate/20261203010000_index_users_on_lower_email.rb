# frozen_string_literal: true

class IndexUsersOnLowerEmail < ActiveRecord::Migration[8.1]
  def up
    raise_on_case_insensitive_duplicates
    execute "UPDATE users SET email = lower(email) WHERE email <> lower(email)"
    execute "UPDATE account_login_change_keys SET login = lower(login) WHERE login <> lower(login)"
    remove_index :users, :email
    add_index :users, "lower(email)", unique: true, name: "index_users_on_lower_email"
  end

  def down
    remove_index :users, name: "index_users_on_lower_email"
    add_index :users, :email, unique: true
  end

  private

  def raise_on_case_insensitive_duplicates
    duplicates = select_values("SELECT lower(email) FROM users GROUP BY lower(email) HAVING COUNT(*) > 1")
    return if duplicates.empty?

    raise "Cannot index users by lower(email): these emails collide when lowercased and must be " \
          "merged or removed first: #{duplicates.join(", ")}"
  end
end
