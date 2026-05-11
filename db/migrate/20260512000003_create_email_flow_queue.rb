# frozen_string_literal: true

class CreateEmailFlowQueue < ActiveRecord::Migration[7.0]
  def change
    create_table :email_flow_queue do |t|
      t.integer  :email_flow_id,            null: false
      t.integer  :email_flow_step_id,       null: false
      t.integer  :email_flow_enrollment_id, null: false
      t.integer  :user_id,                  null: false
      t.string   :status,                   null: false, default: "queued"
      t.datetime :not_before,               null: false
      t.datetime :locked_at
      t.datetime :sent_at
      t.integer  :attempts,                 null: false, default: 0
      t.text     :last_error
      t.timestamps null: false
    end

    add_index :email_flow_queue, %i[status not_before id]
    add_index :email_flow_queue, %i[email_flow_enrollment_id email_flow_step_id], unique: true,
              name: "idx_ef_queue_enrollment_step"
    add_index :email_flow_queue, :locked_at
    add_index :email_flow_queue, :user_id
  end
end
