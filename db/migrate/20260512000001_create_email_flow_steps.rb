# frozen_string_literal: true

class CreateEmailFlowSteps < ActiveRecord::Migration[7.0]
  def change
    create_table :email_flow_steps do |t|
      t.integer :email_flow_id,   null: false
      t.integer :step_number,     null: false
      t.integer :delay_hours,     null: false, default: 0
      t.string  :subject_line,    null: false
      t.string  :preheader_line
      t.text    :email_body_html, null: false
      t.boolean :enabled,         null: false, default: true
      t.timestamps null: false
    end

    add_index :email_flow_steps, :email_flow_id
    add_index :email_flow_steps, %i[email_flow_id step_number], unique: true
  end
end
