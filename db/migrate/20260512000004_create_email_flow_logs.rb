# frozen_string_literal: true

class CreateEmailFlowLogs < ActiveRecord::Migration[7.0]
  def change
    create_table :email_flow_logs do |t|
      t.integer  :email_flow_id
      t.integer  :email_flow_step_id
      t.integer  :email_flow_queue_id
      t.integer  :user_id
      t.string   :email
      t.string   :status,        null: false
      t.string   :subject_line
      t.text     :error_message
      t.datetime :sent_at
      t.timestamps null: false
    end

    add_index :email_flow_logs, %i[user_id status]
    add_index :email_flow_logs, %i[email_flow_id status]
    add_index :email_flow_logs, :created_at
    add_index :email_flow_logs, :email_flow_queue_id, unique: true,
              where: "email_flow_queue_id IS NOT NULL"
  end
end
