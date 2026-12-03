# frozen_string_literal: true

require "rails_helper"

RSpec.describe "/password-resets" do
  let(:user) { create :user, password: "oldpass1!" }

  def create_refresh_token_for(account)
    post "/login", params: {login: account.email, password: "oldpass1!"}, as: :json
    expect(response.parsed_body["refresh_token"]).to be_present
  end

  def refresh_token_count(account)
    ActiveRecord::Base.connection.select_value(
      "SELECT COUNT(*) FROM account_jwt_refresh_keys WHERE user_id = #{account.id.to_i}"
    )
  end

  describe "POST /password-resets" do
    it "sends a password-reset email" do
      post "/password-resets",
           params: {login: user.email},
           as:     :json
      expect(response).to have_http_status(:no_content)
      expect(ActionMailer::Base.deliveries.last).to be_present
    end

    it "returns 204 even if the email does not exist" do
      post "/password-resets",
           params: {login: "nonexistent@example.com"},
           as:     :json
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "POST /reset-password" do
    before(:each) do
      post "/password-resets",
           params: {login: user.email},
           as:     :json
      mail   = ActionMailer::Base.deliveries.last
      body   = mail.text_part&.body&.decoded || mail.html_part&.body&.decoded || mail.body.decoded
      @token = body.match(/key=([^\s"<]+)/)[1]
    end

    it "resets the password" do
      post "/reset-password",
           params: {key: @token, password: "newpass1!"},
           as:     :json
      expect(response).to have_http_status(:success)
      expect { user.reload }.to change(user, :password_hash)
    end

    it "revokes the account's refresh tokens" do
      create_refresh_token_for user

      expect do
        post "/reset-password", params: {key: @token, password: "newpass1!"}, as: :json
      end.to change { refresh_token_count(user) }.from(1).to(0)
    end

    it "rejects an invalid token" do
      post "/reset-password",
           params: {key: "invalid_token", password: "newpass1!"},
           as:     :json
      expect(response).to have_http_status(:unauthorized)
      expect { user.reload }.not_to change(user, :password_hash)
    end
  end
end
