# frozen_string_literal: true

class CreateAccountLoginChangeKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :account_login_change_keys, id: false do |t|
      t.bigint :id, primary_key: true # rubocop:disable Rails/DangerousColumnNames -- Rodauth convention: id is FK to users
      t.string :key, null: false
      t.string :login, null: false
      t.datetime :deadline, null: false
    end

    add_foreign_key :account_login_change_keys, :users, column: :id, on_delete: :cascade
  end
end
