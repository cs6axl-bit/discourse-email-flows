# frozen_string_literal: true

class CreateEmailFlowEnrollments < ActiveRecord::Migration[7.0]
  def change
    create_table :email_flow_enrollments do |t|
      t.integer  :email_flow_id,        null: false
      t.integer  :user_id,              null: false
      t.string   :status,               null: false, default: "active"
      t.integer  :current_step_number
      t.datetime :enrolled_at,          null: false
      t.datetime :last_sent_at
      t.timestamps null: false
    end

    add_index :email_flow_enrollments, %i[email_flow_id user_id], unique: true
    add_index :email_flow_enrollments, :user_id
    add_index :email_flow_enrollments, :status
  end
end
