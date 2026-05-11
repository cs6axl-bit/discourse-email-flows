# frozen_string_literal: true

class EmailFlowStep < ActiveRecord::Base
  self.table_name = "email_flow_steps"

  belongs_to :flow, class_name: "EmailFlow", foreign_key: "email_flow_id"

  validates :email_flow_id, presence: true
  validates :step_number,
            presence: true,
            numericality: { only_integer: true, greater_than: 0 },
            uniqueness: { scope: :email_flow_id }
  validates :delay_hours,
            presence: true,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :subject_line, presence: true
  validates :email_body_html, presence: true

  scope :enabled, -> { where(enabled: true) }
  scope :ordered, -> { order(step_number: :asc) }
end
