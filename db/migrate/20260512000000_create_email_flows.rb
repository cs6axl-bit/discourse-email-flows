# frozen_string_literal: true

class CreateEmailFlows < ActiveRecord::Migration[7.0]
  def change
    create_table :email_flows do |t|
      t.string  :flow_key,                  null: false
      t.string  :name,                      null: false
      t.text    :description
      t.integer :trigger_category_id,       null: false
      t.integer :trigger_notification_level, null: false, default: 3
      t.jsonb   :enrollment_conditions,     null: false, default: {}
      t.boolean :enabled,                   null: false, default: false
      t.timestamps null: false
    end

    add_index :email_flows, :flow_key,            unique: true
    add_index :email_flows, :enabled
    add_index :email_flows, :trigger_category_id
  end
end
