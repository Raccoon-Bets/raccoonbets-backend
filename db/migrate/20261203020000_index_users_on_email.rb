# frozen_string_literal: true

class IndexUsersOnEmail < ActiveRecord::Migration[8.1]
  def change
    add_index :users, :email, unique: true
  end
end
